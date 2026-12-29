// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./LocalScript.sol";

/// @title A trade, so that the event watcher of chapter 8 has something to find
/// @notice Sells token0 for token1, at the price that the pool offers. The account that signs pays, and gets the
/// proceeds.
contract Swap is LocalScript {
    /// @notice Makes the trade, and prints both amounts
    /// @param pair The address of the pool. It is a number here, as ExecuteScript passes all arguments as numbers.
    /// @param amountIn How much of token0 to sell, in its smallest unit
    function run(uint256 pair, uint256 amountIn) external {
        IUniswapV2Pair pool = IUniswapV2Pair(address(uint160(pair)));
        IERC20 token0 = IERC20(pool.token0());
        uint256 key = _signer();

        (uint256 reserve0, uint256 reserve1,) = pool.getReserves();
        uint256 amountOut = _getAmountOut(amountIn, reserve0, reserve1);

        // A V2 pool expects to be paid first, and checks this when it pays out
        vm.startBroadcast(key);
        token0.transfer(address(pool), amountIn);
        pool.swap(0, amountOut, vm.addr(key), "");
        vm.stopBroadcast();

        console.log("amountIn  = %s", amountIn);
        console.log("amountOut = %s", amountOut);
    }
}
