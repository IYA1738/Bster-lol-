//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Account/IAccountsManager.sol";
import "contracts/Account/IAccount.sol";

//后面再想加什么权限
contract AccountsManager is IAccountsManager{

    //reverse-mutex 反向锁 用来保证对Account的余额操作是在受控流程中的
    bool internal _balanceScopeActive;
    mapping(address => bool) supportedAssets;
    mapping(address => address) accounts;

    event SetSupportedAsset(address indexed _asset, bool _isSupported);
    event SettleOnOpen(address indexed _account, address indexed _asset, uint256 _margin);

    error InsufficientMargin(address _account, address _asset, uint256 _margin);

    function balanceScopeActive() external view returns (bool){
          return _balanceScopeActive;
    }

    modifier balanceScope{
        require(!_balanceScopeActive, "AccountsManager: balance scope is not active");
        _balanceScopeActive = true;
        _;
        _balanceScopeActive = false;
    }

    function setSupportedAsset(address _asset, bool _isSupported) external{
        supportedAssets[_asset] = _isSupported;
        emit SetSupportedAsset(_asset, _isSupported);
    }

    function isAssetSupported(address _asset) external view returns (bool){
        return supportedAssets[_asset];
    }

    function settleOnOpen(address _account, address _asset,uint256 _margin) external balanceScope{
        address account = accounts[_account];
        uint256 accountBalance = IAccount(account).getSpecificAssetBalance(_asset);
        if(accountBalance < _margin){
            revert InsufficientMargin(_account, _asset, _margin);
        }
        IAccount(account).lockMargin(_margin);
        emit SettleOnOpen(_account, _asset, _margin);
    }

    function settleOnClose(address _account,address _asset,uint256 _margin, int256 _pnl) external balanceScope{
        address account = accounts[_account];
        // 1) 先把这笔仓的 PnL 作用到账户余额上
        //    _pnl > 0 => 赚钱，账户余额增加
        //    _pnl < 0 => 亏损，账户余额减少
        if (_pnl != 0) {
            IAccount(account).applyDelta(_asset, _pnl);
        }
        // 2) 理论上：亏损不该超过这笔仓位的 margin
        //    如果超过，应该走清算逻辑，而不是普通 close。
        int256 marginAfterPnl = int256(_margin) + _pnl;
        require(marginAfterPnl >= 0, "LOSS_GT_MARGIN");

        // 3) 解锁这笔仓位原本锁住的保证金（只解锁 margin 本身，PnL 已经在上一步 applyDelta 处理过了）
        IAccount(account).unlockMargin(_margin);
        // 4) 可选：再 sanity check 一下账户余额是否 >= 0（防御性检查）
        //    正常来说，如果 LOSS_GT_MARGIN 没被触发，这里不会出问题。
        uint256 accountBalance = IAccount(account).getSpecificAssetBalance(_asset);
        require(accountBalance >= uint256(marginAfterPnl), "ACCOUNT_UNDERWATER");   
    }

    function settleOnLiquidation() external balanceScope{
        
    }

}