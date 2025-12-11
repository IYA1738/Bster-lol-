//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

library AddressesArrayLib {
    function removeStorageItem(address[] storage _array, uint256 _index) internal {
        require(_index < _array.length, "Invalid index");
        _array[_index] = _array[_array.length - 1];
        _array.pop();
    }

}