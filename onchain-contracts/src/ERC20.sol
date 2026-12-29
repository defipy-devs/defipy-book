// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

/// @title A minimal ERC-20 token
/// @notice The test tokens and the pool's LP token both build on this contract. It does what the ERC-20 standard asks
/// for. Who can create and destroy tokens is up to the contract that builds on it.
/// @dev All amounts are in the token's smallest unit. With 18 decimals, one token is 10**18 units.
contract ERC20 {
    /// @notice The name of the token, e.g., "Token A"
    string public name;

    /// @notice The short form of the name, e.g., "TKNA"
    string public symbol;

    /// @notice How many digits of an amount come after the decimal point
    uint8 public constant decimals = 18;

    /// @notice How much of the token exists
    uint256 public totalSupply;

    /// @notice How much each account has
    mapping(address => uint256) public balanceOf;

    /// @notice How much an owner (the first address) lets a spender (the second one) transfer
    mapping(address => mapping(address => uint256)) public allowance;

    /// @notice Tokens have moved. New tokens come from the zero address, and destroyed ones go there.
    /// @param from The account that they come from
    /// @param to The account that they go to
    /// @param value The amount
    event Transfer(address indexed from, address indexed to, uint256 value);

    /// @notice An owner has set how much a spender can transfer
    /// @param owner The account that has the tokens
    /// @param spender The account that can transfer them
    /// @param value The amount, up to which it can do so
    event Approval(address indexed owner, address indexed spender, uint256 value);

    /// @param name_ The name of the token
    /// @param symbol_ The short form of the name
    constructor(string memory name_, string memory symbol_) {
        name = name_;
        symbol = symbol_;
    }

    /// @notice Lets another account transfer the caller's tokens
    /// @param spender The account that can transfer them
    /// @param value The amount, up to which it can do so. The highest possible number means that there is no limit.
    /// @return Always true
    function approve(address spender, uint256 value) external returns (bool) {
        allowance[msg.sender][spender] = value;
        emit Approval(msg.sender, spender, value);
        return true;
    }

    /// @notice Sends the caller's own tokens
    /// @param to The account that they go to
    /// @param value The amount
    /// @return Always true, as the call fails if the caller doesn't have enough
    function transfer(address to, uint256 value) external returns (bool) {
        _transfer(msg.sender, to, value);
        return true;
    }

    /// @notice Sends the tokens of another account, which has allowed this with approve
    /// @param from The account that they come from
    /// @param to The account that they go to
    /// @param value The amount
    /// @return Always true, as the call fails if the account doesn't have enough, or hasn't allowed as much
    function transferFrom(address from, address to, uint256 value) external returns (bool) {
        if (allowance[from][msg.sender] != type(uint256).max) {
            allowance[from][msg.sender] -= value;
        }
        _transfer(from, to, value);
        return true;
    }

    /// @dev Moves tokens. Solidity stops at the subtraction if there aren't enough of them.
    /// @param from The account that they come from
    /// @param to The account that they go to
    /// @param value The amount
    function _transfer(address from, address to, uint256 value) internal {
        balanceOf[from] -= value;
        balanceOf[to] += value;
        emit Transfer(from, to, value);
    }

    /// @dev Creates new tokens
    /// @param to The account that gets them
    /// @param value The amount
    function _mint(address to, uint256 value) internal {
        totalSupply += value;
        balanceOf[to] += value;
        emit Transfer(address(0), to, value);
    }

    /// @dev Destroys tokens
    /// @param from The account that loses them
    /// @param value The amount
    function _burn(address from, uint256 value) internal {
        balanceOf[from] -= value;
        totalSupply -= value;
        emit Transfer(from, address(0), value);
    }
}
