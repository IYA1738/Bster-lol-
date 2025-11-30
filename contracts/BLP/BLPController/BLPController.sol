//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/BLP/BLPController/IBLPController.sol";
import "contracts/BLP/BLPPool/IBLPPool.sol";
import "contracts/Infrastructures/value-interpreter/IValueInterpreter.sol";
import "contracts/Infrastructures/fee-manager/IFeeManager.sol";
import "contracts/Interface/IWETH.sol";
import "@openzeppelin/contracts/utils/math/Math.sol";
import "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

contract BLPController is IBLPController{

    using SafeERC20 for IERC20;

    address public BLPPool;

    address public FEE_MANAGER;
    address public FEE_RESERVER;
    address public VALUE_INTERPRETER;
    address public POLICY_MANAGER;
    
    address public constant WETH = address(0);//占位
    address public immutable DENOMINATION_ASSET;

    uint256 public constant DECIMALS = 10 ** 18;

    bool public allowActionToPool;
    uint8 public reentrancyGuard = 1;

    mapping(address => bool) public allowedAssets;

    event ReceivedETH(address indexed sender, uint256 amount);

    error InvalidAsset(address _asset);
    error ZeroAmount();

    modifier lock(){
        require(reentrancyGuard == 1, "BLP Controller: reentrancy is not allowed");
        reentrancyGuard = 2;
        _;
        reentrancyGuard = 1;
    }

    constructor(
        address _BLPPool,
        address _FEE_MANAGER,
        address _FEE_RESERVER,
        address _VALUE_INTERPRETER,
        address _DENOMINATION_ASSET
    ){
        BLPPool = _BLPPool;
        FEE_MANAGER = _FEE_MANAGER;
        FEE_RESERVER = _FEE_RESERVER;
        VALUE_INTERPRETER = _VALUE_INTERPRETER;
        DENOMINATION_ASSET = _DENOMINATION_ASSET;
    }

    function deposit(
        address _recipient,
        address _asset,
        uint256 _amount
    ) public override lock{
        if(!allowedAssets[_asset]){
            revert InvalidAsset(_asset);
        }
        if(_amount == 0){
            revert ZeroAmount();
        }

        uint256 mintAmount = _calcMintAmount(_asset, _amount);

        uint256 feeAmount = _calcFeeAmount(mintAmount);

        uint256 actualMintAmount = mintAmount - feeAmount;

        _preDepositHook();

        if(_asset != WETH){
            IERC20(_asset).safeTransferFrom(_recipient, BLPPool, _amount);
        }

        IBLPPool(getBLPPool()).mintBLP(_recipient, actualMintAmount);

        _postDepositHook();
    }

    receive() external payable{
        IWETH(WETH).deposit{value: msg.value}();
        deposit(msg.sender, WETH, msg.value);
        emit ReceivedETH(msg.sender, msg.value);
    }


    //这个逻辑是不对的
    function _calcMintAmount(address asset, uint256 amount) private view returns(uint256){
        uint256 nav = IValueInterpreter(VALUE_INTERPRETER).getNAV();
        uint256 assetPrice = IValueInterpreter(VALUE_INTERPRETER).getAssetPrice(asset, DENOMINATION_ASSET);
        uint256 assetValue = Math.mulDiv(amount, assetPrice, DECIMALS, Math.Rounding.Floor);
        uint256 pricePerShare = Math.mulDiv(nav, DECIMALS, IERC20(BLPPool).totalSupply(), Math.Rounding.Ceil);
        return Math.mulDiv(assetValue, DECIMALS, pricePerShare, Math.Rounding.Ceil);
    }

    function _calcFeeAmount(uint256 _mintAmount) private view returns(uint256){
        uint256 fee = IFeeManager(FEE_MANAGER).getFee(address(this),_mintAmount);
        return fee;
    }

    function redeem(address _recipient, address _asset, uint256 _amount) external override lock{

    }

    function getBLPPool() external view returns(address){
        return BLPPool;
    }

    function getFeeManager() external view returns(address){
        return FEE_MANAGER;
    }

    function getFeeReserver() external view returns(address){
        return FEE_RESERVER;
    }

    function getValueInterpreter() external view returns(address){
        return VALUE_INTERPRETER;
    }

    function getDenominationAsset() external view returns(address){
        return DENOMINATION_ASSET;
    }

    function getPolicyManager() external view returns(address){
        return POLICY_MANAGER;
    }

}