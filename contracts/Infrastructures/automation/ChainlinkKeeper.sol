//SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "@chainlink/contracts/src/v0.8/automation/interfaces/KeeperCompatibleInterface.sol";

contract ChainlinkKeeper is KeeperCompatibleInterface{

    function checkUpKeep(bytes calldata checkData)
    external
    view
    override
    returns(bool upKeepNeeded, bytes memory performData){

    }

    function performUpKeep(bytes calldata performData) external override{

    }

}