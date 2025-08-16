// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract SAFIToken is ERC20, Ownable {
    constructor(uint256 initialSupply) ERC20("SAFI Token", "SAFI") Ownable(msg.sender) {
        _mint(msg.sender, initialSupply * 1e18);
    }
}
