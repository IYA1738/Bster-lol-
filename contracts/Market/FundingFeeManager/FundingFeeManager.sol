//SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "contracts/Market/FundingFeeManager/IFundingFeeManager.sol";
import "contracts/Market/FundingFeeManager/CalcFundingRate/ICalcFundingRate.sol";
import "contracts/utils/AddressesArrayLib.sol";
import "contracts/Market/IMarket.sol";


contract FundingFeeManager is IFundingFeeManager {
    using AddressesArrayLib for address[];

    uint256 public constant FUNDING_INTERVAL = 8 hours;
    uint256 public constant FUNDING_OFFSET = 8 hours; //UTC+8

    uint256 public constant BPS = 10000;
    uint256 public constant FUNDING_RATECAP = 200; // 2%

    uint256 public lastExecutedSlot;

    address[] public markets;
    address public immutable marketConfigurator;
    address public immutable chainlinkKeeper;
    address public immutable fundingRateCalculator;
    address public immutable dataProvider;
    address public immutable admin;

    mapping(address => int256) public fundingRateIndex; // market => fundingRateIndex Funding rate指数
    mapping(address => uint256) public marketIndexes; //偏移+1
    mapping(address => bool) public enabledMarkets;

    event MarketAdded(address indexed market);
    event MarketRemoved(address indexed market);
    event FundingRateUpdated(address indexed market, int256 fundingRate);

    error InvalidMarket(address _market);

    modifier onlyChainlinkKeeper{
        require(msg.sender == chainlinkKeeper, "Not chainlink keeper");
        _;
    }

    modifier onlyMarketConfigurator{
        require(msg.sender == marketConfigurator, "Not market configurator");
        _;
    }

    modifier onlyDataProvider{
        require(msg.sender == dataProvider, "Not data provider");
        _;
    }

    modifier onlyAdmin{
        require(msg.sender == admin, "Not admin");
        _;
    }

    constructor(address _marketConfigurator,
     address _chainlinkKeeper, address _fundingRateCalculator, address _dataProvider, address _admin){
        require(_marketConfigurator != address(0) &&
         _chainlinkKeeper != address(0) && 
         _fundingRateCalculator != address(0) 
         && _dataProvider != address(0) 
         && _admin != address(0), "Invalid address");
        marketConfigurator = _marketConfigurator;
        chainlinkKeeper = _chainlinkKeeper;
        fundingRateCalculator = _fundingRateCalculator;
        dataProvider = _dataProvider;
        admin = _admin;
    }

    function _currentSlot() internal view returns(uint256){
        return (block.timestamp - FUNDING_OFFSET) / FUNDING_INTERVAL; //Floor division
    }

    function shouldUpdateFundingFee() external view returns(bool){
        uint256 slot = _currentSlot();
        return slot > lastExecutedSlot;
    }

    // 调用流程：
    // Market检测到需要更新Funding Rate后emit事件
    // Off-chain监听到事件后后端自动拉取来自CEX的K线数据
    // 后端调用updateFundingFee更新Funding Rate
    function updateFundingFee( 
        address market,
        uint256[] calldata high,
        uint256[] calldata low,
        uint256[] calldata close_prev
    ) external onlyDataProvider{
        if(!enabledMarkets[market]){
            revert InvalidMarket(market);
        }
        int256 fundingRate = ICalcFundingRate(fundingRateCalculator).calcFundingRate(
            market,
            high,
            low,
            close_prev
        );
        fundingRateIndex[market] += fundingRate;
        emit FundingRateUpdated(market, fundingRate);
    }

    function addMarket(address _market) external onlyMarketConfigurator{
        require(_market != address(0), "Invalid market address");
        require(!enabledMarkets[_market], "Market already enabled");
        markets.push(_market);
        marketIndexes[_market] = markets.length;
        enabledMarkets[_market] = true;
        emit MarketAdded(_market);
    }

    function removeMarket(address _market) external onlyAdmin{
        require(enabledMarkets[_market], "Market not enabled");
        enabledMarkets[_market] = false;
        uint256 index = marketIndexes[_market];
        require(markets.length != 0, "Cannot remove market in empty list");
        address lastMarket = markets[markets.length - 1];
        marketIndexes[lastMarket] = index;
        markets.removeStorageItem(index - 1);
        delete marketIndexes[_market];
        emit MarketRemoved(_market);
    }

    function getFundingRateIndex(address market) external view returns(int256){
        return fundingRateIndex[market];
    }

    function getLastExecutedSlot() external view returns(uint256){
        return lastExecutedSlot;
    }

    function getMarketConfigurator() external view returns(address){
        return marketConfigurator;
    }

    function getChainlinkKeeper() external view returns(address){
        return chainlinkKeeper;
    }

    function getFundingRateCalculator() external view returns(address){
        return fundingRateCalculator;
    }

    function getDataProvider() external view returns(address){
        return dataProvider;
    }

    function getAdmin() external view returns(address){
        return admin;
    }
}

//Funding rate calculation logic
// longOi 记做lo shortOi 记做so 总oi 记做to
// 定义skew为 (lo - so) / to 范围为-1到1
// ALP TVL为A 占用率影响因子为 A1 范围为0到1 A1等于to / (to + A)
// 占用率权重为AW, OI不平衡权重为OW, AW + OW = 1
// funding rate = (A1 * AW + |skew| * skew * OW) / to, 超过正负2%截断