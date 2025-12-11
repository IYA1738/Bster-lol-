//SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import "contracts/BLP/BLPPool/IBLPPool.sol";
import "contracts/BLP/BLPPool/utils/BLPOwnable.sol";
import "@openzeppelin/contracts/token/ERC20/ERC20.sol";

contract BLPPool is IBLPPool, BLPOwnable , ERC20{

    uint256 internal immutable COOL_DOWN;

    address private immutable CONTROLLER;

    mapping(address => uint256) public redeemCoolDowns;

    modifier onlyController{
        require(msg.sender == CONTROLLER, "BLP Pool: caller is not the comptroller");
        _;
    }

    constructor(
        address _controller,
        address _owner,
        uint256 _delay,
        uint256 _coolDown
    ) BLPOwnable(_owner, _delay) ERC20("BsterLP", "BLP"){
        require(_controller != address(0), "BLP Pool: Invalid address");
        CONTROLLER = _controller;
        COOL_DOWN = _coolDown;
    }

    function mintBLP(address _recipient, uint256 _amount) public onlyController{
        _mint(_recipient, _amount);
    }

    function burnBLP(address _to, uint256 _amount) public onlyController{
        _burn(_to, _amount);
    }

    function getController() external view returns(address){
        return CONTROLLER;
    }

    function getOwner() external view override returns(address){
        return super.getOwner();
    }

    function _setRedeemCoolDown(address _user, uint256 _coolDown) private{
        redeemCoolDowns[_user] = _coolDown;
    }
    
}