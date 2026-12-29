// SPDX-License-Identifier: GPL-3.0-or-later
// script/DeployPool.s.sol
pragma solidity ^0.8.0;

import "forge-std/Script.sol";

/// @title The one function of a Uniswap V2 factory that this script calls
interface IUniswapV2Factory {
    /// @notice Creates the pool for two tokens
    /// @param a One of the tokens. Their order doesn't matter.
    /// @param b The other token
    /// @return The address of the new pool
    function createPair(address a, address b) external returns (address);
}

/// @title Listing 8.11: creates a pool through a Uniswap V2 factory
/// @notice The code is as printed in the book. Listing 8.12 runs it, and passes these four values as environment
/// variables: FACTORY, TOKEN0, and TOKEN1 are addresses, and PRIVATE_KEY is the key to sign with.
/// @dev Unlike the other scripts, this one doesn't check on which chain it runs. Use it on a local test chain only.
contract DeployPool is Script {
    /// @notice Creates the pool, and prints its address
    function run() external {
        address factory = vm.envAddress("FACTORY");
        address token0 = vm.envAddress("TOKEN0");
        address token1 = vm.envAddress("TOKEN1");

        vm.startBroadcast(vm.envUint("PRIVATE_KEY"));
        address pair = IUniswapV2Factory(factory).createPair(token0, token1);
        vm.stopBroadcast();

        console.log("Pair deployed at:", pair);
    }
}
