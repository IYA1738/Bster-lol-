//SPDx-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IAccount{
    function initialize() external;

    function deposit() external;

    function withdraw() external;

    function transfer() external;
}