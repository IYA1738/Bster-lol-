//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Market/IMarket.sol";
import "contracts/Infrastructures/market-configuration/IMarketConfiguration.sol";

contract MarketFactory{
    address public immutable MARKET_IMPL;
    address public immutable MARKET_CONFIGURATION;
    
    event MarketCreated(address newMarket);

    constructor(address _impl, address _marketConfiguration){
        require(_impl != address(0) && _marketConfiguration != address(0), "MarketFactory: Zero address");
        MARKET_IMPL = _impl;
        MARKET_CONFIGURATION = _marketConfiguration;
    }

    function createMarket() external returns(address){
        address market = _clone(MARKET_IMPL);
        IMarket(market).initialize(); //暂时先这样
        IMarketConfiguration(MARKET_CONFIGURATION).registerMarket(market);
        emit MarketCreated(market);
        return market;
    }

    function _clone(address marketImpl) internal returns(address instance){
        assembly{
            let ptr := mload(0x40)

            mstore(
                ptr,
                0x3d602d80600a3d3981f3
            )

            mstore(
                add(ptr, 0x14),
                or(
                    0x363d3d373d3d3d363d730000000000000000000000000000000000000000,
                    shr(0x60, shl(0x60, marketImpl))
                )
            )

            mstore(
                add(ptr, 0x28),
                0x5af43d82803e903d91602b57fd5bf3
            )

            instance := create(0, ptr, 0x37)
        }
        require(instance != address(0), "Clone failed");
    }
}