// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./LocalScript.sol";
import "src/TestToken.sol";
import "src/UniswapV2Factory.sol";

/// @title A pool of our own, from the contracts in src/
/// @notice Deploys a factory and two test tokens, creates their pool, and puts a million of each token into it. The
/// account that signs keeps another million of each, to trade with.
contract DeployToyPool is LocalScript {
    /// @dev A million tokens. Both of ours have 18 decimals.
    uint256 constant MILLION = 1_000_000e18;

    /// @notice Deploys everything, and prints the address of the pool. If the contracts are really on the chain, it
    /// also saves their addresses in deployments/toy-pool.json.
    /// @return pool The new pool
    function run() external returns (UniswapV2Pair pool) {
        uint256 key = _signer();
        address me = vm.addr(key);

        vm.startBroadcast(key);
        UniswapV2Factory factory = new UniswapV2Factory(me);
        TestToken tokenA = new TestToken("Token A", "TKNA", me);
        TestToken tokenB = new TestToken("Token B", "TKNB", me);
        pool = UniswapV2Pair(factory.createPair(address(tokenA), address(tokenB)));

        // To add liquidity, we send the tokens first. The pool sees what has arrived, and mints LP tokens for it.
        tokenA.mint(address(pool), MILLION);
        tokenB.mint(address(pool), MILLION);
        pool.mint(me);

        tokenA.mint(me, MILLION);
        tokenB.mint(me, MILLION);
        vm.stopBroadcast();

        console.log("Pool deployed at:", address(pool));

        // A dry run, without --broadcast, and the tests get here, too, but they leave nothing on the chain
        if (vm.isContext(VmSafe.ForgeContext.ScriptBroadcast)) {
            vm.serializeAddress("toy", "factory", address(factory));
            vm.serializeAddress("toy", "token0", pool.token0());
            vm.serializeAddress("toy", "token1", pool.token1());
            string memory json = vm.serializeAddress("toy", "pool", address(pool));
            vm.createDir("deployments", true);
            vm.writeJson(json, "deployments/toy-pool.json");
        }
    }
}
