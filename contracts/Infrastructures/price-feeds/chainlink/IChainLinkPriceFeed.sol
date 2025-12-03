//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

interface IChainLinkPriceFeed{
    getPrice(address _tokenA, address _tokenB) external view returns(uint256);

    setPriceFeed(address _tokenA, address _tokenB, address _priceFeed) external;
}