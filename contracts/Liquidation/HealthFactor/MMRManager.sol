//SPDX-License-Identifier:MIT

import "contracts/Liquidation/HealthFactor/IMMRManager.sol";

contract MMRManager is IMMRManager{
    struct MarketMMRConfig {
        uint16  mmrMinBps;     // 最低维持保证金率，比如 400 = 4%
        uint16  mmrMaxBps;     // 最大维持保证金率，比如 900 = 9%
        uint256 notionalCap;   // 认为「非常大仓」的规模，比如 500_000e18
        uint16  gammaBps;      // 曲线形状参数，放大10000倍存，比如 10000=1.0, 15000=1.5
    }
    
    mapping(address => MarketMMRConfig) public marketMMRConfigs;

    address public marketConfiguration;

    event MarketMMRConfigured(address indexed market, uint16 mmrMinBps, 
    uint16 mmrMaxBps, uint256 notionalCap, uint16 gammaBps);

    modifier onlyMarketConfiguration(){
        require(msg.sender == marketConfiguration, "MMR Manager: Only market configuration allowed");
        _; 
    }

    function configurateMarketSetup(
        address _market, 
        uint16 _mmrMinBps, 
        uint16 _mmrMaxBps,
        uint256 _notionalCap,
        uint16 _gammaBps) external override onlyMarketConfiguration{
        require(_market != address(0), "MMR Manager: Invalid market address");
        require(marketMMRConfigs[_market].mmrMinBps == 0, "MMR Manager: Market already configured");
        marketMMRConfigs[_market].mmrMinBps = _mmrMinBps;
        marketMMRConfigs[_market].mmrMaxBps = _mmrMaxBps;
        marketMMRConfigs[_market].notionalCap = _notionalCap;
        marketMMRConfigs[_market].gammaBps = _gammaBps;
        emit MarketMMRConfigured(_market, _mmrMinBps, _mmrMaxBps, _notionalCap, _gammaBps);
    }

}