//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IMMRManager {
    function configurateMarketSetup(
        address _market, 
        uint16 _mmrMinBps, 
        uint16 _mmrMaxBps,
        uint256 _notionalCap,
        uint16 _gammaBps) external;
}