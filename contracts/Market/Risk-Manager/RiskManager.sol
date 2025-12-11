//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Market/Risk-Manager/IRiskManager.sol";

//暂时只有Funding rate的风控参数
contract RiskManager is IRiskManager{

    mapping(address => RiskManagerState) public riskStates;

    address public immutable MARKET_CONFIGURATOR;

    event RiskManagerStateUpdated(address indexed market);

    constructor(address _marketConfigurator) {
        MARKET_CONFIGURATOR = _marketConfigurator;
    }

    function getRiskManagerState(address market) external view returns(RiskManagerState memory){
        return riskStates[market];
    }

    function setRiskManagerState(address market, RiskManagerState memory state) external {
        riskStates[market] = state;
        emit RiskManagerStateUpdated(market);
    }
}