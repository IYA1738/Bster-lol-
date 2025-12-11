//SPDX-License-Identifier: MIT
pragma solidity >= 0.8.0 <0.9.0;

interface IBLPPool{
    function mintBLP(address _recipient, uint256 _amount) external;

    function burnBLP(address _from, uint256 _amount) external;

    function getOwner() external view returns(address);
}