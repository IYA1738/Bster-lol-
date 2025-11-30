//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

interface IBLPController{
    function deposit() external;

    function redeem() external;

    function getBLPPool() external view returns(address);
}