//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Market/IMarket.sol";
import "contracts/Account/IAccountsManager.sol";
import "contracts/Infrastructures/fee-manager/IFeeManager.sol";
import "contracts/Infrastructures/positions-manager/IPositionsManager.sol";
import "contracts/Liquidation/ILiquidation.sol";
import "contracts/Infrastructures/price-feeds/IOraclesAggregator.sol";
import "contracts/Market/FundingFeeManager/IFundingFeeManager.sol";
import "contracts/Market/MarketConfig/IMarketConfig.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";
import "contracts/Account/IAccountsManager.sol";

contract Market is IMarket{

    address public immutable tokenA;
    address public immutable tokenB;

    address public immutable POSITIONS_MANAGER;
    address public immutable FEE_MANAGER;
    address public immutable ORACLES_AGGREGATOR;
    address public immutable POLICY_MANAGER;
    address public immutable ACCOUNT_MANAGER;
    address public immutable LIQUIDATION;
    address public immutable FUNDING_FEE_MANAGER;
    address public immutable MARKET_CONFIG;

    uint256 public lastUpdatedFundingTime;
    
    uint256 public maxLeverage;
    uint256 public longOI;
    uint256 public shortOI;

    uint256 public constant DECIMALS = 10 ** 18;
    uint256 public constant FUNDING_INTERVAL = 8 hours;
    uint256 public constant FUNDING_OFFSET = 8 hours; //UTC+8

    event PositionOpened(address indexed user, IPositionsManager.PositionInfo positionInfo);
    event FundingRateShouldBeUpdated(address indexed market);

    error InvalidLeverage(address caller, uint256 _leverage);
    error MinimumAcceptableAmountNotMet(uint256 actualAssetSize, uint256 _minAcceptableAmount);

    function initialize() external{

    }

    function openPosition(IMarket.UserActionType _userActionType, uint256 _margin, uint256 _leverage, uint256 _minAcceptableAmount) external override {
        if(_leverage > maxLeverage || _leverage == 0){
            revert InvalidLeverage(msg.sender, _leverage);
        }

        (uint256 actualPositionSize, uint256 pairRate) = _preOpenPositionHook(_userActionType, _margin, _leverage, _minAcceptableAmount);

        IAccountsManager(ACCOUNT_MANAGER).settleOnOpen();

        bool isLong = _userActionType == IMarket.UserActionType.Long;

        IPositionsManager.PositionInfo memory positionInfo = IPositionsManager.PositionInfo({
            user: msg.sender,
            market: address(this),
            isLong: isLong,
            entryPrice: pairRate,
            //liquidationPrice: liquidationPrice,  这个不要了 不给链上初始清算价了 清算的时候再实时算

            entryFundingRateIndex: IFundingFeeManager(FUNDING_FEE_MANAGER).getFundingRateIndex(address(this)),
            positionSize: actualPositionSize,
            margin: _margin
        });

        IPositionsManager(POSITIONS_MANAGER).addPosition(positionInfo);

        _postOpenPositionHook();

        emit PositionOpened(msg.sender, positionInfo);
    }

    function _preOpenPositionHook(IMarket.UserActionType _userActionType,uint256 _margin, uint256 _leverage, uint256 _minAcceptableAmount) private returns(uint256, uint256){
        uint256 rawPositionSize = _margin * _leverage;

        uint256 fee = IFeeManager(FEE_MANAGER).calcOpenPositionFee(msg.sender, address(this), rawPositionSize, _leverage);

        uint256 actualPositionSize = rawPositionSize - fee; // base on denominationAsset(usually tokenB)

        uint256 pairRate = IOraclesAggregator(ORACLES_AGGREGATOR).getPairRate(tokenA, tokenB);

        uint256 actualAssetSize = Math.mulDiv(actualPositionSize, DECIMALS, pairRate, Math.Rounding.Ceil); //base on tokenA

        if(actualAssetSize < _minAcceptableAmount){
            revert MinimumAcceptableAmountNotMet(actualAssetSize, _minAcceptableAmount);
        }

        uint256 liquidationPrice = ILiquidation(LIQUIDATION).calcLiquidationPrice(
            address(this),
            _userActionType,
            _margin,
            actualPositionSize
        );

        return (actualPositionSize, pairRate);
    }

    function _postOpenPositionHook(IMarket.UserActionType _userActionType, uint256 _actualPositionSize) private{
        if(_userActionType == IMarket.UserActionType.OPEN_LONG){
            longOI += _actualPositionSize;
        } else if(_userActionType == IMarket.UserActionType.OPEN_SHORT){
            shortOI += _actualPositionSize;
        }
    }

    //这个应该废弃了， 给Chainlink自动化更新 funding rate
    function _shouldUpdateFundingRate() internal {
        uint256 currentFundingSlot = IFundingFeeManager(FUNDING_FEE_MANAGER).getCurrentFundingSlot();

        uint256 marketFundingSlot = (lastUpdatedFundingTime - FUNDING_OFFSET)/ FUNDING_INTERVAL;

        if(currentFundingSlot != marketFundingSlot){
            emit FundingRateShouldBeUpdated(address(this)); //链下监听到事件后去调用funding fee manager给当前市场更新funding rate
            lastUpdatedFundingTime = block.timestamp;
        }
    }

    function closePosition(IMarket.UserActionType _userActionType) external{
        IPositionsManager.PositionInfo memory positionInfo = IPositionsManager(POSITIONS_MANAGER).getPosition(address(this), msg.sender);
        (int256 netPnl, int256 fundingFee, int256 closeFee) = _preClosePositionHook();

        IFeeManager(FEE_MANAGER).chargeFee(IFeeManager.FeeType.CLOSE_POSITION_FEE, msg.sender, address(this), closeFee);
        IFeeManager(FEE_MANAGER).chargeFee(IFeeManager.FeeType.FUNDING_FEE, msg.sender, address(this), fundingFee);

        IPositionsManager(POSITIONS_MANAGER).removePosition(address(this), msg.sender);

        IAccountsManager(ACCOUNT_MANAGER).settleOnClose(msg.sender, netPnl);

        _postClosePositionHook();
    }

    // 计算pnl 收funding fee和各种fee
    function _preClosePositionHook() private returns(int256 netPnl_, int256 fundingFee_, int256 closeFee_){
        //先结算总额
        IPositionsManager.PositionInfo memory positionInfo = IPositionsManager(POSITIONS_MANAGER).getPosition(address(this), msg.sender);
        uint256 pairRate = IOraclesAggregator(ORACLES_AGGREGATOR).getPairRate(tokenA, tokenB);
        // rate = new * OFFSET / old 相对于entry时的涨跌幅百分比
        // diff = positionSize * rate
        // int256 pricePnl = isLong
        //? int256(diff) - int256(positionSize)
        //: int256(positionSize) - int256(diff);
        // int fundingFee = positionSize * (fundingRateIndex - entryFundingRateIndex) / 1e18
        // int closeFee = closeRate * positionSize
        // int netPnl = pnl - fundingFee - closeFee
        uint256 rate = Math.mulDiv(pairRate, DECIMALS, positionInfo.entryPrice, Math.Rounding.Floor);
        uint256 diff = Math.mulDiv(positionInfo.positionSize, rate, DECIMALS, Math.Rounding.Floor);
        int256 pricePnl = positionInfo.isLong
        ? int256(diff) - int256(positionInfo.positionSize)
        : int256(positionInfo.positionSize) - int256(diff);
        int256 fundingRateIndex = IFundingFeeManager(FUNDING_FEE_MANAGER).getFundingRateIndex(address(this));

        //   deltaIndex > 0：多头付钱给空头
        //       多仓 fundingFee < 0
        //       空仓 fundingFee > 0
        //   deltaIndex < 0：空头付钱给多头
        //       多仓 fundingFee > 0
        //       空仓 fundingFee < 0
        int256 deltaIndex = fundingRateIndex - positionInfo.entryFundingRateIndex;
        int256 rawFunding = int256(positionInfo.positionSize * deltaIndex) / int256(1e18);
        fundingFee_ = positionInfo.isLong ? rawFunding : -rawFunding;
        
        uint16 closeFeeRate = IMarketConfig(MARKET_CONFIG).getMarketCloseFeeRate(address(this));
        closeFee_ = Math.mulDiv(positionInfo.positionSize, closeFeeRate, DECIMALS, Math.Rounding.Ceil);
        netPnl_ = pricePnl + fundingFee_ - closeFee_;
    }

    //
    function _postClosePositionHook() private{
        
    }

    function getLongOI() external view returns(uint256){
        return longOI;
    }

    function getShortOI() external view returns(uint256){
        return shortOI;
    }

}