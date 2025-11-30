//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Market/IMarket.sol";

contract Market is IMarket{

    address public immutable tokenA;
    address public immutable tokenB;

    constructor(address _tokenA, address _tokenB){
        tokenA = _tokenA;
        tokenB = _tokenB;
    }

    function openMarketOrder(IMarket.UserActionType _userActionType, uint256 _margin, uint256 _leverage) external {

    }

}