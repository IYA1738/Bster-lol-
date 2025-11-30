//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IMarket{
    enum UserActionType{
        MARKET_OPEN_LONG,
        MARKET_OPEN_SHORT,
        LIMIT_OPEN_LONG,
        LIMIT_OPEN_SHORT,
        MARKET_CLOST_LONG,
        MARKET_CLOST_SHORT,
        LIMIT_CLOST_LONG,
        LIMIT_CLOST_SHORT
    }
}