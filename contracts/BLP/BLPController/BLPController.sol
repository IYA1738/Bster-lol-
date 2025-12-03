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
    event Redeemed(address indexed recipient, address indexed asset, uint256 amount);

    error InvalidAsset(address _asset);
    error ZeroAmount();
    error ZeroAddress();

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

        uint256 actualMintAmount = _preDepositHook();

        if(_asset != WETH){
            IERC20(_asset).safeTransferFrom(_recipient, BLPPool, actualMintAmount);
        }

        IBLPPool(getBLPPool()).mintBLP(_recipient, actualMintAmount);

        _postDepositHook();
    }

    receive() external payable{
        IWETH(WETH).deposit{value: msg.value}();
        deposit(msg.sender, WETH, msg.value);
        emit ReceivedETH(msg.sender, msg.value);
    }

    function redeem(address _recipient, address _asset, uint256 _amount) external override lock{
        if(allowedAssets[_asset] == false){
            revert InvalidAsset(_asset);
        }
        if(_recipient == address(0)){
            revert ZeroAddress();
        }
        if(_amount == 0){
            revert ZeroAmount();
        }
        uint256 actualRedeemAmount = _preRedeemHook();

        IBLPPool(getBLPPool()).burnBLP(msg.sender, actualRedeemAmount);

        if(_asset != WETH){
            IERC20(_asset).safeTransfer(_recipient, _amount);
        } else {
            IWETH(WETH).withdraw(_amount);
            payable(_recipient).transfer(_amount);
        }

        _postRedeemHook();
        
        emit Redeemed(_recipient, _asset, _amount);
    }

    function _preRedeemHook(address _asset, uint256 _shareAmount) private view returns(uint256){
        uint256 nav = IValueInterpreter(VALUE_INTERPRETER).getNAV();
        uint256 pricePerShare = Math.mulDiv(nav, DECIMALS, IERC20(getBLPPool()).totalSupply(), Math.Rounding.Ceil);
        uint256 denominationAmount = Math.mulDiv(_shareAmount, pricePerShare, DECIMALS, Math.Rounding.Ceil); //Asset amount in denomination asset
        uint256 pairRate = IValueInterpreter(VALUE_INTERPRETER).getAssetPrice(_asset, DENOMINATION_ASSET);
        uint256 rawAssetAmount = Math.mulDiv(denominationAmount, DECIMALS, pairRate, Math.Rounding.Ceil); //convert to asset amount
        uint256 fee = IFeeManager(FEE_MANAGER).calcRedeemAmountAfterFee(rawAssetAmount);
        IFeeManager(FEE_MANAGER).chargeFee(IFeeManager.FeeType.LP_REDEEM_FEE, getBLPPool(), _asset, fee);
        uint256 actualAssetAmount = rawAssetAmount - fee;
        return actualAssetAmount;
    }

    function _postRedeemHook() private {
        // Placeholder for post-redeem logic
    }

    function _preDepositHook(address _asset, uint256 _assetAmount) private {
        uint256 nav = IValueInterpreter(VALUE_INTERPRETER).getNAV();
        uint256 pricePerShare = Math.mulDiv(nav, DECIMALS, IERC20(getBLPPool()).totalSupply(), Math.Rounding.Ceil);
        uint256 pairRate = IValueInterpreter(VALUE_INTERPRETER).getAssetPrice(_asset, DENOMINATION_ASSET);
        uint256 denominationAmount = Math.mulDiv(_assetAmount, pairRate, DECIMALS, Math.Rounding.Ceil); //convert to denomination asset
        uint256 rawSharesAmount = Math.mulDiv(denominationAmount, DECIMALS, pricePerShare, Math.Rounding.Ceil); //convert to shares
        
        uint256 fee = IFeeManager(FEE_MANAGER).calcDepositAmountAfterFee(rawSharesAmount);
        IFeeManager(FEE_MANAGER).chargeFee(IFeeManager.FeeType.LP_DEPOSIT_FEE, getBLPPool(), address(getBLPPool()), fee);
        uint256 actualSharesAmount = rawSharesAmount - fee;
        return actualSharesAmount;
    }

    function _postDepositHook() private {
        // Placeholder for post-deposit logic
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