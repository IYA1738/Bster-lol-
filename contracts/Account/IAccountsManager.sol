//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

interface IAccountsManager{
    function isAssetSupported(address _asset) external view returns (bool);

    function balanceScopeActive() external view returns (bool);
}