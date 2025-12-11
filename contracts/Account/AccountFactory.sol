//SPDX-License-Identifier:MIT
pragma solidity 0.8.30;

import "contracts/Account/IAccount.sol";

contract AccountFactory{
    address public immutable ACCOUNT_IMPL;

    event AccountCreated(address newAccount);

    constructor(address _impl){
        ACCOUNT_IMPL = _impl;
    }

    function createAccount() external returns(address){
        address account = _clone(ACCOUNT_IMPL);
        IAccount(account).initialize(); //暂时先这样
        emit AccountCreated(account);
        return account;
    }

    function _clone(address _impl) internal returns(address instance){
        assembly{
            let ptr := mload(0x40)
            mstore(
                ptr,
                0x3d602d80600a3d3981f3
            )

            mstore(
                add(ptr, 0x14),
                or(
                    0x363d3d373d3d3d363d730000000000000000000000000000000000000000,
                    shr(0x60, shl(0x60, _impl))
                )
            )

            mstore(
                add(ptr, 0x28),
                0x5af43d82803e903d91602b57fd5bf3
            )

            instance := create(0, ptr, 0x37)

        }
        require(instance != address(0), "AccountFactory: Failed to create account");
        return instance;
    }
}