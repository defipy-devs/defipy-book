// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./UniswapV2Pair.sol";

/// @title The Uniswap V2 factory, for learning
/// @notice It creates the pools, one for each pair of tokens, and remembers where they are.
///
/// This is UniswapV2Factory.sol from https://github.com/Uniswap/v2-core, changed in December 2026 to compile with
/// Solidity 0.8. Use it on a local test chain only.
/// @dev The comments with three slashes are ours. All others are Uniswap's.
contract UniswapV2Factory {
    /// @notice The account that gets the protocol fee. While it is the zero address, as in the toy example, the fee is
    /// off.
    address public feeTo;

    /// @notice The only account that can change feeTo and feeToSetter
    address public feeToSetter;

    /// @notice The pool of two tokens, in either order, or the zero address if there is none yet
    mapping(address => mapping(address => address)) public getPair;

    /// @notice All pools, in the order in which they were created
    address[] public allPairs;

    /// @notice There is a new pool
    /// @dev The last value, which has no name, is the number of pools so far.
    /// @param token0 The token with the lower address
    /// @param token1 The token with the higher address
    /// @param pair The address of the pool
    event PairCreated(address indexed token0, address indexed token1, address pair, uint);

    /// @param _feeToSetter The account that can switch the protocol fee on and off
    constructor(address _feeToSetter) {
        feeToSetter = _feeToSetter;
    }

    /// @notice Counts the pools
    /// @return The number of pools that this factory has created
    function allPairsLength() external view returns (uint) {
        return allPairs.length;
    }

    /// @notice Creates the pool for two tokens. This is the function that Listing 8.11 calls.
    /// @dev With create2, the pool's address depends on this factory, on the two tokens, and on the code of the pool,
    /// but not on what was deployed before. So anybody can calculate it in advance.
    /// @param tokenA One of the tokens. Their order doesn't matter.
    /// @param tokenB The other token
    /// @return pair The address of the new pool
    function createPair(address tokenA, address tokenB) external returns (address pair) {
        require(tokenA != tokenB, 'UniswapV2: IDENTICAL_ADDRESSES');
        (address token0, address token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        require(token0 != address(0), 'UniswapV2: ZERO_ADDRESS');
        require(getPair[token0][token1] == address(0), 'UniswapV2: PAIR_EXISTS'); // single check is sufficient
        bytes memory bytecode = type(UniswapV2Pair).creationCode;
        bytes32 salt = keccak256(abi.encodePacked(token0, token1));
        assembly {
            pair := create2(0, add(bytecode, 32), mload(bytecode), salt)
        }
        UniswapV2Pair(pair).initialize(token0, token1);
        getPair[token0][token1] = pair;
        getPair[token1][token0] = pair; // populate mapping in the reverse direction
        allPairs.push(pair);
        emit PairCreated(token0, token1, pair, allPairs.length);
    }

    /// @notice Switches the protocol fee on or off. Only feeToSetter can do this.
    /// @param _feeTo The account that gets the fee, or the zero address for no fee
    function setFeeTo(address _feeTo) external {
        require(msg.sender == feeToSetter, 'UniswapV2: FORBIDDEN');
        feeTo = _feeTo;
    }

    /// @notice Hands over the control of the protocol fee. Only feeToSetter can do this.
    /// @param _feeToSetter The account that controls it from now on
    function setFeeToSetter(address _feeToSetter) external {
        require(msg.sender == feeToSetter, 'UniswapV2: FORBIDDEN');
        feeToSetter = _feeToSetter;
    }
}
