//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Account/IAccountsManager.sol";
import "contracts/Interface/IWETH.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

//暂时先只支持u本位开仓先
contract Account{
    using SafeERC20 for IERC20;

    address public immutable owner;
    bool public onlyOnceInitialized;

    address public constant denominationAssetForAccounting = 0x833589fcd6edb6e08f4c7c32d4f71b54bda02913; //usdc address on Base mainnet
    address public constant WETH = 0x4200000000000000000000000000000000000006; //weth address on Base mainnet
    address public accountsManager;
    mapping(address => uint256) public assetBalances;
    mapping(address => uint256) public freeMargin;
    uint256 public volumeTraded;
    uint8 public vipLevel;
    uint8 public reentrancyGuard = 1;

    event Deposit(address indexed user,  address indexed asset, uint256 amount);
    event Withdraw(address indexed recipient, address indexed asset, uint256 amount);
    event LockMargin(address indexed user, address indexed asset, uint256 amount);
    event UnlockMargin(address indexed user, address indexed asset, uint256 amount);
    event ApplyDelta(address indexed user, address indexed asset, int256 delta);

    error InvalidAsset(address _asset);
    error ZeroAmount();
    error ZeroAddress();

    modifier lock{
        require(reentrancyGuard == 1, "Account: reentrant call");
        reentrancyGuard = 2;
        _;
        reentrancyGuard = 1;
    }

    modifier onlyInitializing{
        require(!onlyOnceInitialized, "Account: already initialized");
        _;
        onlyOnceInitialized = true;
    }

    modifier onlyOwner(){
        require(msg.sender == owner, "Account: caller is not the owner");
        _;
    }

    //Reverse-mutex control
    modifier onlyBalanceFlow{
        require(msg.sender == accountsManager, "Account: caller is not the accounts manager"); 
        require(IAccountsManager(accountsManager).balanceScopeActive(), "Account: balance scope is not active");
        _;
    }

    function initialize() onlyInitializing external {
        // Implementation of initialize function
    }

    function deposit(address _asset, uint256 _amount) external lock{
        if(IAccountsManager(accountsManager).isAssetSupported(_asset) == false){
            revert InvalidAsset(_asset);
        }
        if(_amount == 0){
            revert ZeroAmount();
        }
        _deposit(_asset, _amount);
    }

    function _deposit(address _asset, uint256 _amount) private{
        if(_asset != WETH){
            IERC20(_asset).safeTransferFrom(msg.sender, address(this), _amount);
        }
        assetBalances[_asset] += _amount;
        emit Deposit(msg.sender, _asset, _amount);
    }

    function withdraw(address _to, address _asset, uint256 _amount) external lock{
        if(IAccountsManager(accountsManager).isAssetSupported(_asset) == false){
            revert InvalidAsset(_asset);
        }
        if(_to == address(0)){
            revert ZeroAddress();
        }
        if(_amount == 0){
            revert ZeroAmount();
        }
        _withdraw(_to, _asset, _amount);
    }

    function _withdraw(address _to, address _asset, uint256 _amount) private{
        assetBalances[_asset] -= _amount;
        if(_asset != WETH){
            IERC20(_asset).safeTransfer(_to, _amount);
        } else{
            IWETH(WETH).withdraw(_amount);
            payable(_to).call{value: _amount}("");
        }
        emit Withdraw(_to, _asset, _amount);
    }

    function getSpecificAssetBalance(address _asset) external view returns(uint256){
        return assetBalances[_asset];
    }

    //暂时先看USDC
    function lockMargin(uint256 _margin) external onlyBalanceFlow{
        // _margin一定小于余额 在market中check了
        freeMargin[denominationAssetForAccounting] -= _margin;
        emit LockMargin(msg.sender,denominationAssetForAccounting , _margin);
    }

    function unlockMargin(uint256 _margin) external onlyBalanceFlow{
        freeMargin[denominationAssetForAccounting] += _margin;
        emit UnlockMargin(msg.sender,denominationAssetForAccounting , _margin);
    }

    function getFreeMargin(address _asset) external view returns(uint256){
        return freeMargin[_asset];
    }

    function applyDelta(address _asset, int256 _delta) external onlyBalanceFlow{
        if(_delta == 0){
            return;
        } else if(_delta > 0){
            assetBalances[_asset] += uint256(_delta);
        } else{
            assetBalances[_asset] = assetBalances[_asset] >= uint256(-_delta) ?
                assetBalances[_asset] - uint256(-_delta) :
                0;
        }
        emit ApplyDelta(msg.sender, _asset, _delta);
    }
}