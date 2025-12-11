//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IMarket{
    enum UserActionType{
        OPEN_LONG,
        OPEN_SHORT,
        CLOSE_LONG,
        CLOSE_SHORT
    }

    function initialize() external;

    function openPosition() external;

    function clostPosition() external;

    function getLongOI() external view returns(uint256);

    function getShortOI() external view returns(uint256);
}