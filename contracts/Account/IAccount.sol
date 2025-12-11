//SPDx-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IAccount{
    function initialize() external;

    function deposit() external;

    function withdraw() external;

    function transfer() external;

    function getSpecificAssetBalance(address _asset) external view returns(uint256);

    function lockMargin(uint256 _margin) external;

    function unlockMargin(uint256 _margin) external;

    function applyDelta(address _asset, int256 _delta) external;
}