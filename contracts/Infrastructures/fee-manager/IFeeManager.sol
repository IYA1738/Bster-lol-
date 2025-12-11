//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IFeeManager{
    enum FeeType{
        OPEN_POSITION_FEE,
        CLOSE_POSITION_FEE,
        LIQUIDATION_FEE,
        FUNDING_FEE,
        LP_REDEEM_FEE,
        LP_DEPOSIT_FEE
    }

    function chargeFee(FeeType _feeType, address _payer, address _asset,uint256 _amount) external returns(uint256);

    function configurateMarketSetup(
        address _market, 
        uint16 _maxDynamicFeeRate, 
        uint16 _openPositionFeeRate,
        uint16 _closePositionFeeRate) external;
}