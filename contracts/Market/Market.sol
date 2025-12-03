//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Market/IMarket.sol";
import "contracts/Account/IAccountsManager.sol";
import "contracts/Infrastructures/fee-manager/IFeeManager.sol";
import "contracts/Infrastructures/positions-manager/IPositionsManager.sol";
import "contracts/Liquidation/ILiquidation.sol";
import "contracts/Infrastructures/price-feeds/IOraclesAggregator.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";

contract Market is IMarket{

    address public immutable tokenA;
    address public immutable tokenB;

    address public immutable POSITIONS_MANAGER;
    address public immutable FEE_MANAGER;
    address public immutable ORACLES_AGGREGATOR;
    address public immutable POLICY_MANAGER;
    address public immutable ACCOUNT_MANAGER;
    address public immutable LIQUIDATION;

    int256 public fundingRate;
    
    uint256 public fundingFeePeriod = 8 hours;
    uint256 public maxLeverage;
    uint256 public longOI;
    uint256 public shortOI;

    uint256 public constant DECIMALS = 10 ** 18;

    event PositionOpened(address indexed user, IPositionsManager.PositionInfo positionInfo);

    error InvalidLeverage(address caller, uint256 _leverage);
    error MinimumAcceptableAmountNotMet(uint256 actualAssetSize, uint256 _minAcceptableAmount);

    function initialize() external{

    }

    function openPosition(IMarket.UserActionType _userActionType, uint256 _margin, uint256 _leverage, uint256 _minAcceptableAmount) external override {
        if(_leverage > maxLeverage || _leverage == 0){
            revert InvalidLeverage(msg.sender, _leverage);
        }

        (uint256 liquidationPrice, uint256 pairRate) = _preOpenPositionHook(_userActionType, _margin, _leverage, _minAcceptableAmount);

        IAccountsManager(ACCOUNT_MANAGER).lockMargin(msg.sender, _margin);

        IPositionsManager.PositionInfo memory positionInfo = IPositionsManager.PositionInfo({
            user: msg.sender,
            market: address(this),
            entryPrice: pairRate,
            liquidationPrice: liquidationPrice,
            accuratedFundingFee: 0,
            positionSize: actualPositionSize,
            margin: _margin
        })

        IPositionsManager(POSITION_MANAGER).addPosition(positionInfo);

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

        return liquidationPrice, pairRate;
    }

    function _postOpenPositionHook(IMarket.UserActionType _userActionType, uint256 _actualPositionSize) private{
        if(_userActionType == IMarket.UserActionType.OPEN_LONG){
            longOI += _actualPositionSize;
        } else if(_userActionType == IMarket.UserActionType.OPEN_SHORT){
            shortOI += _actualPositionSize;
        }
    }

    function closePosition(IMarket.UserActionType _userActionType) external override{

    }

}