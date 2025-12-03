//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

contract Account{
    bool onlyOnceInitialized;

    address public constant denominationAssetForAccounting = 0x; //usdc address
    uint256 public accountBalance;
    uint256 public lockedMargin;
    uint256 public volumeTraded;
    uint8 public vipLevel;

    modifier onlyInitializing{
        require(!onlyOnceInitialized, "Account: already initialized");
        _;
        onlyOnceInitialized = true;
    }
    function initialize() onlyInitializing external {
        // Implementation of initialize function
    }

    function deposit() external {
        // Implementation of deposit function
    }

    function withdraw() external {
        // Implementation of withdraw function
    }

    function transfer() external {
        // Implementation of transfer function
    }

    function openPosition() external {
        // Implementation of openPosition function
    }

    function closePosition() external {
        // Implementation of closePosition function
    }

    receive() external payable {
        // Implementation of receive function
    }
}