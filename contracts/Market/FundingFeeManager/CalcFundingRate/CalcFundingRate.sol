//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

import "contracts/Market/IMarket.sol";
import "contracts/Market/Risk-Manager/IRiskManager.sol";
import "contracts/BLP/BLPPool/IBLPPool.sol";
import "contracts/Market/FundingFeeManager/CalcFundingRate/ICalcFundingRate.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";

// On-Chain Calculation for transparancy
// 结算用的费率计算on-chain, 展示用的费率计算off-chain
contract CalcFundingRate is ICalcFundingRate{
    address public immutable RISK_MANAGER;
    address public immutable BLP_POOL;

    uint256 public constant BPS = 10_000;
    uint256 public constant VOL_FACTOR_MAX = 2e18; //Base 1e18
    uint256 public constant VOL_FACTOR_MIN = 0.1e18;

    constructor(address riskManager_, address blpPool_) {
        RISK_MANAGER = riskManager_;
        BLP_POOL = blpPool_;
    }

    //曲线在定义域上连续，无可套利数值跳变
    function calcFundingRate(
        address market,
        uint256[] calldata high,
        uint256[] calldata low,
        uint256[] calldata close_prev
    ) external view override returns(int256){
        int256 deltaOI = calcOIDelta(IMarket(market).getLongOI(), IMarket(market).getShortOI()); // 基础费率因子
        uint256 exposureRate = calcExposureRate(market); //敞口风险因子
        uint256 atr = calATR(high, low, close_prev);
        uint256 volFactor = calcVolFactorFromATR(market, atr);// 基于ATR的波动因子

        // deltaOI 是 1e18 标尺的小数：deltaOI = x * 1e18
        // deltaOI2 = (deltaOI^2 / 1e18)  仍是 1e18 标尺
        // deltaOI3 = (deltaOI2 * deltaOI / 1e18) 仍是 1e18 标尺
        // 由于 deltaOI 自身就是 1e18 的整数倍，除以 1e18 一定整除，不会有精度丢失，也不用四舍五入
        // 因此也不用mulDiv了， 更省gas
        // 溢出安全证明:
        // 因为rawDeltaOI = (longOI - shortOI) / (longOI + shortOI), 值域 [-1, 1](详细证明见calcOIDelta()函数)
        // 因为DeltaOI = rawDeltaOI * 1e18, 所以值域 [-1e18, 1e18]
        // 因为中间过程的DeltaOI2 = DeltaOI * DeltaOI, 所以值域 [0, 1e36]
        // 因为最终DeltaOI2还需要除以1e18, 所以值域 [0, 1e18]
        // 中间过程的DeltaOI3同上, 最终DeltaOI3同上
        // 因为int256最大值5.7e76, 1e18 < 1e36 < 5.7e76
        // 结论无论中间过程还是最终数值都不会溢出
        int256 deltaOI2 = (deltaOI * deltaOI) / int256(1e18);
        int256 deltaOI3 = (deltaOI2 * deltaOI) / int256(1e18);

        IRiskManager.RiskManagerState memory rs = IRiskManager(RISK_MANAGER).getRiskManagerState(market);
        // rs == riskState 包含:
        // int256 k;        // 1e18 控制曲线初始斜率
        // int256 qk;       // 1e18 控制曲线后段增长幅度（多空急剧不平衡时）
        // int256 w0;       // 1e18 基础费率权重
        // int256 wOcc;     // 1e18 敞口因子权重
        // int256 wVol;     // 1e18 波动因子权重
        // uint256 FMaxBps; // funding 上限（绝对值），通常2%

        // 基础费率曲线 y = k * x + qk * x^3, 一次函数保证靠近0轴有一定数值， 三次函数保证增长非线性剧增
        // qk远小于k 控制曲线增速
        int256 baseFee = rs.k * deltaOI / int256(1e18) + rs.qk * deltaOI3 / int256(1e18);//除1e18去掉多余标尺

        // amp为权重和, amp值域[0,∞]
        int256 amp = rs.w0 + 
            rs.wOcc * int256(exposureRate) / int256(1e18) +
            rs.wVol * (int256(volFactor) - int256(1e18)) / int256(1e18);

        int256 fundingRate1e18 = baseFee * amp / int256(1e18);

        // 用 FMaxBps 把 funding 截断到 ±FMax（1e18 标尺）
        // FMaxBps 是 bps（1e4 = 100%），所以乘 1e14 变成 1e18 标尺
        int256 cap1e18 = int256(rs.FMaxBps) * int256(1e14);
        if (fundingRate1e18 > cap1e18) {
            fundingRate1e18 = cap1e18;
        } else if (fundingRate1e18 < -cap1e18) {
            fundingRate1e18 = -cap1e18;
        }

        return fundingRate1e18;
    }

    function calcExposureRate(address market) public view override returns(uint256){
        IRiskManager.RiskManagerState memory riskState = IRiskManager(RISK_MANAGER).getRiskManagerState(market);
        uint16 riskBudgetRate = riskState.riskBudgetRate; // it is not 1e18, range is 0 to 10000
        if(riskBudgetRate == 0){
            return 0;
        }
        uint256 tvl = IBLPPool(BLP_POOL).getTVL(); //Base denomination asset, 1e18
        if(tvl == 0){
            return 0;
        }

        uint256 longOI = IMarket(market).getLongOI();
        uint256 shortOI = IMarket(market).getShortOI();

        uint256 riskBudget = Math.mulDiv(tvl, riskBudgetRate, BPS, Math.Rounding.Ceil);
        if (riskBudget == 0) {
            return 0;
        }
        
        int256 deltaOI = calcOIDelta(longOI, shortOI);
        uint256 abs_deltaOI;
        if(deltaOI >= 0){
            abs_deltaOI = uint256(deltaOI);
        }else{
            abs_deltaOI = uint256(-deltaOI); // 数值保证不会溢出, 直接转换
        }

        uint256 exposureRate_ = Math.mulDiv(
            abs_deltaOI, 1e18, riskBudget, Math.Rounding.Ceil); //1e18做标尺，防止精度丢失

        if(exposureRate_ > 1e18){   //exposureRate_是[0,1]的系数, 1e18表示1
            exposureRate_ = 1e18;
        }
        return exposureRate_;
    }

    //复杂度不会太高 O(21)复杂度循环
    function calATR(
        uint256[] calldata high,
        uint256[] calldata low,
        uint256[] calldata close_prev //数组内均为1e18精度价格
    ) public pure override returns(uint256 atr_){
        uint256 len = high.length;
        require(len >= 14 && len <=21, "data length is too short or long");
        require(low.length == len && close_prev.length == len, "Invalid data length");

        uint256 sumTr = 0;
        for(uint256 i = 0; i < len;){
            //这里可以优化gas
            //uint256 tr1 = high[i] - low[i];
            //uint256 tr2 = high[i] > close_prev[i] ? high[i] - close_prev[i] : close_prev[i] - high[i];
            //uint256 tr3 = low[i] > close_prev[i] ? low[i] - close_prev[i] : close_prev[i] - low[i];
            //sumTr += max(tr1, max(tr2, tr3));
            //减少calldata读取和减少运算
            uint256 h = high[i];
            uint256 l = low[i];
            uint256 cPrev = close_prev[i];

            uint256 maxHC = max(h, cPrev);
            uint256 minLC = min(l, cPrev);
            uint256 tr = maxHC - minLC;
            sumTr += tr;

            unchecked {
                i++;
            }
        }
        uint256 lastClose = close_prev[len - 1];
        require(lastClose != 0, "Invalid lastClose");
        atr_ = Math.mulDiv(sumTr, 1e18, len * lastClose, Math.Rounding.Ceil);
        return atr_; //无量纲且精度1e18的ATR
    }

    function calcVolFactorFromATR(address market, uint256 atr) public view override returns(uint256){
        IRiskManager.RiskManagerState memory riskState = IRiskManager(RISK_MANAGER).getRiskManagerState(market);
        if(atr == 0){
            return 1e18; //无波动取中性
        }
        uint256 r = Math.mulDiv(atr, 1e18, riskState.v_ref, Math.Rounding.Ceil);
        if(r > VOL_FACTOR_MAX){
            r = VOL_FACTOR_MAX;
        } else if(r < VOL_FACTOR_MIN){
            r = VOL_FACTOR_MIN;
        }
        return r;
    }

    function calcOIDelta(uint256 longOI, uint256 shortOI) public pure override returns(int256){
        uint256 totalOI = longOI + shortOI;
        if (totalOI == 0) {
            return 0;
        }

        int256 OIDiff;
        uint256 diff;
        if (longOI >= shortOI) {
            diff = longOI - shortOI;
            OIDiff = int256(diff);
        } else {
            diff = shortOI - longOI;
            OIDiff = -int256(diff);
        }

        uint256 ratio1e18 = Math.mulDiv(diff, 1e18, totalOI, Math.Rounding.Ceil);
        int256 signedRatio = longOI >= shortOI ? int256(ratio1e18) : -int256(ratio1e18);

        return signedRatio; //1e18
        // rawDeltaOI = (longOI - shortOI) / (longOI + shortOI)
        // DeltaOI = rawDeltaOI * 1e18
        // 所有非负数L，S满足性质 |L - S| <= L + S
        // 所以rawDeltaOI的值域 [-1, 1]，因为DeltaOI = rawDeltaOI * 1e18
        // 所以DeltaOI的值域 [-1e18, 1e18]
    }

    function max(uint256 a, uint256 b) internal pure returns(uint256){
        return a > b ? a : b;
    }

    function min(uint256 a, uint256 b) internal pure returns(uint256){
        return a < b ? a : b;
    }

    function getRiskManager() external view override returns(address){
        return RISK_MANAGER;
    }

    function getBLPPool() external view override returns(address){
        return BLP_POOL;
    }
}