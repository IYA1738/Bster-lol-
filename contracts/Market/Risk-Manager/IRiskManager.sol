//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IRiskManager{
    struct RiskManagerState{
        int256 k;        // 1e18 控制曲线初始斜率
        int256 qk;       // 1e18 控制曲线后段增长幅度（多空急剧不平衡时）
        int256 w0;       // 1e18 基础费率权重
        int256 wOcc;     // 1e18 敞口因子权重
        int256 wVol;     // 1e18 波动因子权重
        uint256 FMaxBps; // funding 上限（绝对值）
        uint16 riskBudgetRate;
    }

    function getRiskManagerState(address market) external view returns(RiskManagerState memory);

    function setRiskManagerState(address market, RiskManagerState memory state) external;
}
