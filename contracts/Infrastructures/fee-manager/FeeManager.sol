//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Infrastructures/fee-manager/IFeeManager.sol";

contract FeeManager is IFeeManager{
    mapping(address => bool) public enableFeeForMarket;
    mapping(address => FeeInfoForMarket) public feeInfoForMarkets;
    mapping(address => uint256) public usersVolumeInMarket;
    mapping(uint8 => uint16) public vipLevelToMarketDiscountRate;
    mapping(uint8 => uint16) public vipLevelToBLPDiscountRate;

    uint256 public constant BPS = 10_000; // basis points

    event MarketFeeConfigured(address indexed market, uint16 maxDynamicFeeRate, uint16 openPositionFeeRate, uint16 closePositionFeeRate);

    struct FeeInfoForMarket{
        uint16 maxDynamicFeeRate; // the maximum dynamic fee rate in basis points
        uint16 openPositionFeeRate; // in basis points
        uint16 closePositionFeeRate; // in basis points
    }

    struct FeeInfoForUser{
        uint16 marketDiscountRate; //e.g., 1000 means 10% discount
        uint16 BLPDiscountRate; //e.g., 500 means 5% discount
    }

    struct FeeInfoForBLP{
        uint16 depositFeeRate; // in basis points
        uint16 withdrawFeeRate; // in basis points
    }

    address public marketConfiguration;

    modifier onlyMarketConfiguration(){
        require(msg.sender == marketConfiguration, "Only Market Configuration can call this function");
        _;
    }

    function configurateMarketSetup(
        address _market, 
        uint16 _maxDynamicFeeRate, 
        uint16 _openPositionFeeRate,
         uint16 _closePositionFeeRate) external override onlyMarketConfiguration{
        require(_market != address(0), "Fee Manager: Invalid market address");
        require(enableFeeForMarket[_market] == false, "Fee Manager: Market already configured");
        enableFeeForMarket[_market] = true;
        FeeInfoForMarket storage feeInfo = feeInfoForMarkets[_market];
        feeInfo.maxDynamicFeeRate = _maxDynamicFeeRate;
        feeInfo.openPositionFeeRate = _openPositionFeeRate;
        feeInfo.closePositionFeeRate = _closePositionFeeRate;
        emit MarketFeeConfigured(_market, _maxDynamicFeeRate, _openPositionFeeRate, _closePositionFeeRate);
    }
    
    function getEnableFeeForMarket(address _market) public view returns(bool){
        return enableFeeForMarket[_market];
    }

    function chargeFee(FeeType _feeType, address _payer, address _asset,uint256 _amount) external override returns(uint256){
        // Implementation of fee charging logic
        return 0;
    }
}

// 涉及费用:BLP deposit/withdraw fee， market open/close position fee， market funding fee
// configuration需要到Fee Manager注册费率