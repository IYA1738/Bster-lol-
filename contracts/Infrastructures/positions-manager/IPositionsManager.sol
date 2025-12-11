// SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

interface IPositionsManager {
    struct PositionInfo {
        address user;

        address market;
        bool    isLong;              // 多 / 空

        uint256 positionSize;        // 仓位名义规模，1e18，绝对值

        uint256 entryPrice;          // 开仓均价 1e18
        
        uint256 margin;              // 当前仓位保证金 1e18

        int256  accumulatedFunding;  // 已累计的资金费PnL（可正可负），1e18
        
        uint256 lastFundingIndex;    // 上次结算时看到的 funding index，1e18
    }

    function getPosition(address market, address user)
        external
        view
        returns (PositionInfo memory);

    function savePosition(PositionInfo calldata position) external;

    function clearPosition(address market, address user) external;
}