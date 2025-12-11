//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

interface ICalcFundingRate {
    function calcFundingRate(
        address market,
        uint256[] calldata high,
        uint256[] calldata low,
        uint256[] calldata close_prev
    ) external view returns (int256);

    function calcExposureRate(address market) external view returns (uint256);

    function calATR(
        uint256[] calldata high,
        uint256[] calldata low,
        uint256[] calldata close_prev
    ) external pure returns (uint256);

    function calcVolFactorFromATR(address market, uint256 atr) external view returns (uint256);

    function calcOIDelta(uint256 longOI, uint256 shortOI) external pure returns (int256);

    function getRiskManager() external view returns (address);

    function getBLPPool() external view returns (address);
}