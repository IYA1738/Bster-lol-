//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

contract MarketConfig {
   struct MarketBasicInfo {
      uint256 marketCap;
      uint16 openFeeRate;
      uint16 closeFeeRate;
   }

   mapping(address => MarketBasicInfo) public marketBasicInfos;

   function getMarketBasicInfo(address _market) public view returns(MarketBasicInfo memory){
      return marketBasicInfos[_market];
   }

   function getMarketCloseFeeRate(address _market) public view returns(uint16){
      return marketBasicInfos[_market].closeFeeRate;
   }
   
}