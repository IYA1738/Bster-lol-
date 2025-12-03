//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Account/IAccountsManager.sol";
import "contracts/Interface/IWETH.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract Account{
    using SafeERC20 for IERC20;

    bool onlyOnceInitialized;

    address public constant denominationAssetForAccounting = 0x; //usdc address
    address public constant WETH = 0x; //weth address
    address public accountsManager;
    mapping(address => uint256) public assetBalances;
    mapping(address => uint256) public freeMargin;
    uint256 public volumeTraded;
    uint8 public vipLevel;
    uint8 public reentrancyGuard = 1;

    event Deposit(address indexed user,  address indexed asset, uint256 amount);
    event Withdraw(address indexed recipient, address indexed asset, uint256 amount);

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
            payable(_to).call{value: _amount}();
        }
        emit Withdraw(_to, _asset, _amount);
    }

    function openPosition() external lock{
        // Implementation of openPosition function
    }

    function _preOpenPosition() private {
        // Implementation of _preOpenPosition function
    }

    function _postOpenPosition() private {
        // Implementation of _postOpenPosition function
    }

    function closePosition() external lock{
        // Implementation of closePosition function
    }

    function _preClosePosition() private {
        // Implementation of _preClosePosition function
    }

    function _postClosePosition() private {
        // Implementation of _postClosePosition function
    }

    function liquidatePosition() external lock{
        // Implementation of liquidatePosition function
    }

    function _preLiquidatePosition() private {
        // Implementation of _preLiquidatePosition function
    }

    function _postLiquidatePosition() private {
        // Implementation of _postLiquidatePosition function
    }

    receive() external payable {
        // Implementation of receive function
    }
}