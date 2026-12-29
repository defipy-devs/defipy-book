// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./LocalScript.sol";

/// @title A simple rebalance, for Listing 8.15
/// @notice The two test tokens stand for assets of the same value, like two stablecoins. So the pool is in balance when
/// it holds the same amount of both. After a large trade, this script deposits what is missing on the short side.
/// @dev It sends each step as a transaction of its own, which is fine on a local chain. On a public one, others could
/// trade in between, so it would take a contract that does all of it at once, with a limit on the price.
contract Rebalance is LocalScript {
    /// @notice Brings the pool back into balance, and prints the result. If it is in balance already, nothing happens.
    /// @param pair The address of the pool. It is a number here, as ExecuteScript passes all arguments as numbers.
    function run(uint256 pair) external {
        IUniswapV2Pair pool = IUniswapV2Pair(address(uint160(pair)));
        uint256 key = _signer();
        address me = vm.addr(key);

        (uint256 reserve0, uint256 reserve1,) = pool.getReserves();
        if (reserve0 == reserve1) {
            console.log("The pool is in balance already");
            return;
        }

        // The token that the pool is short of comes in
        bool zeroIn = reserve0 < reserve1;
        (uint256 reserveIn, uint256 reserveOut) = zeroIn ? (reserve0, reserve1) : (reserve1, reserve0);
        IERC20 tokenIn = IERC20(zeroIn ? pool.token0() : pool.token1());
        IERC20 tokenOut = IERC20(zeroIn ? pool.token1() : pool.token0());
        uint256 depositAmt = reserveOut - reserveIn;

        // A pool only mints LP tokens for both of its tokens, so we first swap a part of the deposit.
        // This is SwapDeposit from chapter 3.
        uint256 swapIn = _getSwapDeposit(depositAmt, reserveIn);
        uint256 swapOut = _getAmountOut(swapIn, reserveIn, reserveOut);

        vm.startBroadcast(key);
        tokenIn.transfer(address(pool), swapIn);
        pool.swap(zeroIn ? 0 : swapOut, zeroIn ? swapOut : 0, me, "");
        tokenIn.transfer(address(pool), depositAmt - swapIn);
        tokenOut.transfer(address(pool), swapOut);
        uint256 liquidity = pool.mint(me);
        vm.stopBroadcast();

        (reserve0, reserve1,) = pool.getReserves();
        console.log("deposited = %s", depositAmt);
        console.log("liquidity = %s", liquidity);
        console.log("reserve0  = %s", reserve0);
        console.log("reserve1  = %s", reserve1);
    }

    /// @notice Calculates how much of a deposit to swap, so that the rest and what the swap pays match the new price
    /// @dev With the reserve r and the deposit d, this is the solution s of 997 * s**2 + 1997 * r * s = 1000 * r * d.
    /// The numbers come from the fee of 0.3%: 3988009 is 1997**2, 3988000 is 4 * 997 * 1000, and 1994 is 2 * 997.
    /// @param depositAmt The whole deposit
    /// @param reserveIn The pool's reserve of the same token
    /// @return The part of the deposit to swap, rounded down
    function _getSwapDeposit(uint256 depositAmt, uint256 reserveIn) internal pure returns (uint256) {
        return (_sqrt(reserveIn * (3988009 * reserveIn + 3988000 * depositAmt)) - 1997 * reserveIn) / 1994;
    }

    /// @notice Calculates the square root, rounded down (Newton's method)
    /// @param y The number
    /// @return z Its square root
    function _sqrt(uint256 y) internal pure returns (uint256 z) {
        z = y;
        uint256 x = y / 2 + y % 2;
        while (x < z) {
            z = x;
            x = (y / x + x) / 2;
        }
    }
}
