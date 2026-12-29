// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./ERC20.sol";

/// @title A token without any value, which its owner can mint freely
/// @notice The toy pool holds two of them, in place of real tokens such as WETH and USDC.
contract TestToken is ERC20 {
    /// @notice The only account that can mint
    address public immutable owner;

    /// @param name_ The name of the token
    /// @param symbol_ The short form of the name
    /// @param owner_ The account that can mint
    constructor(string memory name_, string memory symbol_, address owner_) ERC20(name_, symbol_) {
        owner = owner_;
    }

    /// @notice Creates new tokens. Only the owner can do this.
    /// @param to The account that gets them
    /// @param value The amount, in the token's smallest unit
    function mint(address to, uint256 value) external {
        require(msg.sender == owner, "TestToken: only the owner can mint");
        _mint(to, value);
    }
}
