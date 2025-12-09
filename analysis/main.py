import numpy as np
import pandas as pd
import matplotlib.pyplot as plt

# ================== 价格模拟 & ATR ==================

def simulate_price_series(n = 2000, price0 = 2397, sigma = 0.02, seed = 42):
    '''
        n: 价格序列长度
        price0: 初始价格
        sigma: 每根K线的大致波动(标准差)
    '''    
    rng = np.random.default_rng(seed=seed)

    # 随机收益
    rets = rng.normal(loc = 0.0, scale = sigma, size = n)
    prices = price0 * np.exp(np.cumsum(rets))

    df = pd.DataFrame(index = pd.RangeIndex(n))
    df["close"] = prices

    # 用一点噪声造出 OHLC
    intra_noise = rng.normal(loc = 0.0, scale = sigma / 2, size = n)
    df["open"] = df["close"].shift(1).fillna(price0)
    df["high"] = df[["open", "close"]].max(axis=1) * (1 + np.abs(intra_noise))
    df["low"]  = df[["open", "close"]].min(axis=1) * (1 - np.abs(intra_noise))

    return df[["open", "high", "low", "close"]]


def compute_atr_pct(df, n = 14):
    '''
        返回：最新一根K对应的 ATR%（无量纲，如 0.018 = 1.8%）
    '''
    high = df["high"]
    low  = df["low"]
    close_prev = df["close"].shift(1)

    tr1 = high - low
    tr2 = (high - close_prev).abs()
    tr3 = (low  - close_prev).abs()

    tr = pd.concat([tr1, tr2, tr3], axis=1).max(axis=1)

    atr = tr.rolling(window = n, min_periods = n).mean()
    last_atr = atr.iloc[-1]

    if pd.isna(last_atr):
        return np.nan  # 数据太短时就先 NaN

    last_close = df["close"].iloc[-1]
    atr_pct = last_atr / last_close    # 去量纲
    return float(atr_pct)


def vol_factor_from_atr_pct(atr_pct, v_ref = 0.02, v_min = 0.5, v_max = 2.0):
    '''
        把 ATR 百分比变成一个波动放大因子 vol_factor
        atr_pct = ATR / price
        v_ref   = 中性参考波动，比如 2%
    '''
    if np.isnan(atr_pct):
        return 1.0   # 算不出来的时候就当中性

    r = atr_pct / v_ref
    vol_factor = np.clip(r, v_min, v_max)
    return float(vol_factor)


# ================== 占用因子 ==================

def occupy_rate_model(TVL, longOI, shortOI, risk_budget = 0.2, gamma = 1.5):
    '''
        TVL:        ALP 总锁仓量
        longOI:     多头未平仓名义（array 或标量）
        shortOI:    空头未平仓名义（array 或标量）
        risk_budget:风险预算比例, 0~1 之间，比如 0.2 = 愿意拿 20% TVL 扛净敞口
        返回：u ∈ [0,1]，越接近 1 说明越逼近净敞口风险阈值
    '''
    if TVL <= 0:
        return 0.0
    if risk_budget <= 0:
        return 1.0

    net_OI  = np.abs(longOI - shortOI)    # 净敞口
    risk_abs = TVL * risk_budget          # 允许的最大净敞口(绝对值)

    u_raw = net_OI / risk_abs             # 原始占用率，无量纲
    u = np.clip(u_raw, 0.0 , 1.0)         # 截断到 [0,1]
    u = u ** gamma                        # 靠近 1 时更陡

    return u


# ================== funding 曲线 ==================

def funding_rate_model(x, occupy, vol_factor,
                       k=0.0032, qk=0.000016, F_max=0.02,
                       w0=1.0, w_occ=0.3, w_vol=0.2, beta=2.0):
    """
    x:          多空偏离因子 = (L - S) / (L + S)
    occupy:     占用因子 u ∈ [0,1]
    vol_factor: 波动因子
    F_max:      资金费率上限（绝对值，小数形式，0.02 = 2%）
    """
    # 关键：对 x 做一层幂变换，让平衡附近更“钝”，远离平衡更“凶”
    x_eff = np.sign(x) * (np.abs(x) ** beta)

    base = k * x_eff + qk * x_eff**3
    amp  = w0 + w_occ * occupy + w_vol * (vol_factor - 1.0)

    y = base * amp
    y = np.clip(y, -F_max, F_max)  # 仍然是 ±2% 截断
    return y


# ================== 模拟一条路径 ==================

n = 1250                           # 之前 2500 的一半
rng = np.random.default_rng(seed=42)

# OI 序列长度和价格统一用 n
base_oi = rng.uniform(1000, 2000, size=n)
long_oi  = base_oi * (1 + rng.normal(0.0, 0.8, size=n))
short_oi = base_oi * (1 + rng.normal(0.0, 0.8, size=n))

long_oi  = np.maximum(long_oi, 500)
short_oi = np.maximum(short_oi, 200)

# x: 带符号的多空偏离
x = (long_oi - short_oi) / (long_oi + short_oi)

# 模拟一段价格序列，用来算 ATR
price_df  = simulate_price_series(n = n, price0 = 2397, sigma = 0.02, seed = 1)
atr_pct   = compute_atr_pct(price_df, n = 14)
vol_factor = vol_factor_from_atr_pct(atr_pct, v_ref = 0.02, v_min = 0.5, v_max = 2.0)

print(f"atr_pct = {atr_pct:.4%}, vol_factor = {vol_factor:.3f}")

# 占用因子 u（逐点算）
TVL = 10_000_000         # 随便给个 ALP TVL
u = occupy_rate_model(TVL, long_oi, short_oi, risk_budget = 0.2, gamma = 1.5)

# 最终 funding rate（小数形式，比如 0.002 = 0.2%）
funding_rate = funding_rate_model(x, u, vol_factor)

# 转为百分比方便画图（这里已经是截断后的值 * 100）
funding_rate_pct = funding_rate * 100.0   # 单位：%

oi_diff = long_oi - short_oi              # OI 差（带符号）
R = long_oi / short_oi                    # L/S ratio

df = pd.DataFrame({
    "long_oi":       long_oi,
    "short_oi":      short_oi,
    "x":             x,
    "occupy":        u,
    "funding_rate":  funding_rate,
    "funding_pct":   funding_rate_pct,
    "oi_diff":       oi_diff,
    "ls_ratio":      R,
})

print(df.head())


# ================== 两张核心图 ==================

# 1) funding vs L/S ratio（单位：%）
plt.figure()
plt.scatter(df["ls_ratio"], df["funding_pct"], s=5)
plt.axhline(0, linewidth=0.8)
plt.axvline(1.0, linestyle='--')
plt.axvline(2.0, linestyle='--')
plt.axvline(3.0, linestyle='--')
plt.xlabel("L/S ratio (long_oi / short_oi)")
plt.ylabel("funding rate (%)")
plt.title("Funding vs L/S ratio")

ax = plt.gca()
ax.ticklabel_format(style='plain', axis='y')
plt.grid(True)

# 2) funding vs OI 差（单位：%）
plt.figure()
plt.scatter(df["oi_diff"], df["funding_pct"], s=5)
plt.axhline(0, linewidth=0.8)
plt.axvline(0.0, linestyle='--')
plt.xlabel("OI diff = long_oi - short_oi")
plt.ylabel("funding rate (%)")
plt.title("Funding vs OI difference")

ax = plt.gca()
ax.ticklabel_format(style='plain', axis='y')
plt.grid(True)

plt.show()