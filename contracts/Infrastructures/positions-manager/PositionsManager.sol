//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

contract PositionsManager{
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

    event PositionAdded(address indexed market , address indexed user);
    event PositionRemoved(address indexed market , address indexed user);

    mapping(bytes32 => PositionInfo) public positions; // keccak256(market, user)

    function getPosition(bytes32 key) external view returns (PositionInfo memory){
        return positions[key];
    }

    function addPosition(PositionInfo calldata position) external {
        bytes32 key = keccak256(abi.encodePacked(position.market, position.user));
        positions[key] = position;
        emit PositionAdded(position.market, position.user);
    }

    function removePosition(bytes32 key) external {  
        emit PositionRemoved(positions[key].market, positions[key].user);
        delete positions[key];
    }
}