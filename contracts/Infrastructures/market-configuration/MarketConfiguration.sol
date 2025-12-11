//SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "contracts/Infrastructures/market-configuration/IMarketConfiguration.sol";

contract MarketConfiguration is IMarketConfiguration{
    function registerMarket(address _market) external override {
        // Implementation of market registration logic
    }
}