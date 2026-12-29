// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "forge-std/Script.sol";

/// @title What a trader needs of a token
interface IERC20 {
    /// @notice Says how much an account has
    /// @param account The account
    /// @return The amount, in the token's smallest unit
    function balanceOf(address account) external view returns (uint256);

    /// @notice Sends the caller's own tokens
    /// @param to The account that they go to
    /// @param value The amount
    /// @return Whether it has worked
    function transfer(address to, uint256 value) external returns (bool);
}

/// @title What a trader needs of a Uniswap V2 pool
/// @dev UniswapV2Pair.sol explains these functions in more detail
interface IUniswapV2Pair {
    /// @notice Names the first token
    /// @return Its address, which is the lower one of the two
    function token0() external view returns (address);

    /// @notice Names the second token
    /// @return Its address
    function token1() external view returns (address);

    /// @notice Says what the pool has on record
    /// @return reserve0 The reserve of token0
    /// @return reserve1 The reserve of token1
    /// @return blockTimestampLast When the reserves were last recorded, as a Unix time
    function getReserves() external view returns (uint112 reserve0, uint112 reserve1, uint32 blockTimestampLast);

    /// @notice Makes a trade, after you have sent the token that you sell
    /// @param amount0Out How much of token0 you want
    /// @param amount1Out How much of token1 you want
    /// @param to The account that gets it
    /// @param data Empty for a normal trade
    function swap(uint256 amount0Out, uint256 amount1Out, address to, bytes calldata data) external;

    /// @notice Adds liquidity, after you have sent both tokens
    /// @param to The account that gets the LP tokens
    /// @return liquidity The amount of LP tokens
    function mint(address to) external returns (uint256 liquidity);
}

/// @title What the scripts of the toy example have in common
/// @notice They only run on a local Anvil node, and they sign with one of its test accounts.
abstract contract LocalScript is Script {
    /// @dev Anvil's test accounts come from this phrase. Everybody knows it, so never send anything of value to them.
    string constant TEST_MNEMONIC = "test test test test test test test test test test test junk";

    /// @notice Finds the key to sign with: PRIVATE_KEY if it is set, as in DeployPool.s.sol, or else Anvil's first one
    /// @dev The scripts call this before they send anything, so this is also where they stop on any other chain.
    /// @return The private key, as a number
    function _signer() internal view returns (uint256) {
        require(block.chainid == 31337, "These scripts are for a local Anvil node only");
        return vm.envOr("PRIVATE_KEY", vm.deriveKey(TEST_MNEMONIC, 0));
    }

    /// @notice Calculates what a Uniswap V2 pool pays
    /// @dev It keeps x * y the same (chapter 3). The fee is 0.3% of what comes in, so only 997 of 1,000 units count.
    /// @param amountIn How much comes in
    /// @param reserveIn The pool's reserve of the token that comes in
    /// @param reserveOut The pool's reserve of the token that goes out
    /// @return How much goes out, rounded down
    function _getAmountOut(uint256 amountIn, uint256 reserveIn, uint256 reserveOut) internal pure returns (uint256) {
        uint256 amountInWithFee = amountIn * 997;
        return amountInWithFee * reserveOut / (reserveIn * 1000 + amountInWithFee);
    }
}
