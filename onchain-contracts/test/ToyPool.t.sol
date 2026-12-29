// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "forge-std/Test.sol";
import "../script/DeployToyPool.s.sol";
import "../script/Rebalance.s.sol";
import "../script/Swap.s.sol";

/// @title Tests of the pool and the scripts
/// @notice They don't need a node. Run them with `forge test`.
contract ToyPoolTest is Test {
    /// @dev A new pool for each test
    UniswapV2Pair pool;

    /// @dev The account that the scripts sign with
    address me;

    /// @notice Runs before each test, and deploys the pool with the same script as on the test chain
    function setUp() public {
        pool = new DeployToyPool().run();
        me = TestToken(pool.token0()).owner();
    }

    /// @dev What the pool has on record, without the time
    /// @return reserve0 The reserve of token0
    /// @return reserve1 The reserve of token1
    function reserves() internal view returns (uint256 reserve0, uint256 reserve1) {
        (reserve0, reserve1,) = pool.getReserves();
    }

    /// @notice The factory knows the pool in both directions, and the first deposit gets the right amount of LP tokens
    function test_the_pool_starts_with_a_million_of_each() public view {
        UniswapV2Factory factory = UniswapV2Factory(pool.factory());
        assertEq(factory.allPairsLength(), 1);
        assertEq(factory.getPair(pool.token0(), pool.token1()), address(pool));
        assertEq(factory.getPair(pool.token1(), pool.token0()), address(pool));
        assertLt(uint160(pool.token0()), uint160(pool.token1()), "a pool sorts its tokens by address");

        (uint256 reserve0, uint256 reserve1) = reserves();
        assertEq(reserve0, 1_000_000e18);
        assertEq(reserve1, 1_000_000e18);
        // The square root of the product, of which the first 1,000 units stay locked in the pool
        assertEq(pool.totalSupply(), 1_000_000e18);
        assertEq(pool.balanceOf(me), 1_000_000e18 - 1000);
    }

    /// @notice A trade pays exactly what x * y = k leads to, after the fee
    function test_swap_pays_the_price_of_the_formula() public {
        uint256 before = TestToken(pool.token1()).balanceOf(me);
        new Swap().run(uint160(address(pool)), 20_000e18);

        // 1,000,000 * 19,940 / (1,000,000 + 19,940), as 0.3% of the 20,000 is the pool's fee
        uint256 paid = TestToken(pool.token1()).balanceOf(me) - before;
        assertEq(paid, uint256(1_000_000e18) * 19_940e18 / 1_019_940e18);
        (uint256 reserve0, uint256 reserve1) = reserves();
        assertEq(reserve0, 1_020_000e18);
        assertEq(reserve1, 1_000_000e18 - paid);
    }

    /// @notice The pool refuses a single unit more than the formula allows, but pays the exact amount
    function test_swap_reverts_when_it_asks_for_too_much() public {
        uint256 amountOut = uint256(1_000_000e18) * 19_940e18 / 1_019_940e18;
        vm.startPrank(me);
        TestToken(pool.token0()).transfer(address(pool), 20_000e18);
        vm.expectRevert("UniswapV2: K");
        pool.swap(0, amountOut + 1, me, "");
        pool.swap(0, amountOut, me, "");
    }

    /// @notice Whatever the size of the trade, the rebalance makes both sides equal again
    /// @param amountIn The size of the trade, for which forge tries many random numbers
    function testFuzz_rebalance_after_a_swap(uint256 amountIn) public {
        amountIn = bound(amountIn, 1e6, 900_000e18);
        new Swap().run(uint160(address(pool)), amountIn);
        new Rebalance().run(uint160(address(pool)));

        (uint256 reserve0, uint256 reserve1) = reserves();
        assertEq(reserve0, 1_000_000e18 + amountIn);
        assertEq(reserve1, reserve0);
    }

    /// @notice A tenth of the LP tokens gets a tenth of both reserves back
    function test_burn_pays_out_a_share_of_both_tokens() public {
        vm.startPrank(me);
        pool.transfer(address(pool), 100_000e18);
        (uint256 amount0, uint256 amount1) = pool.burn(me);
        assertEq(amount0, 100_000e18);
        assertEq(amount1, 100_000e18);
    }

    /// @notice The scripts only run on Anvil's chain. Here, we pretend to be on Ethereum.
    function test_scripts_refuse_any_other_chain() public {
        vm.chainId(1);
        DeployToyPool script = new DeployToyPool();
        vm.expectRevert("These scripts are for a local Anvil node only");
        script.run();
    }
}
