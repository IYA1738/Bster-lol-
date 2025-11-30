//SPDX-License-Identifier:MIT
pragma solidity >=0.8.0 <0.9.0;

contract BeaconProxy is IBeaconProxy{
    address public immutable BEACON;

    

    function getBeacon() external view returns(address){
        return BEACON;
    }
}