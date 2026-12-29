"""The contract examples of chapter 8, on a local test chain.

    python chapter8.py

Listings 8.10 to 8.12 deploy a pool and read its address, as printed in the
book. Listings 8.13 to 8.15 look for large swaps and rebalance the pool. In the
book they watch a pool on Ethereum. Here they watch one of our own, which
script/DeployToyPool.s.sol deploys from the contracts in src/.

If Anvil isn't running yet, this script starts it, and stops it at the end.
"""

import json
import os
import shutil
import subprocess
import sys
import time
from pathlib import Path

from eth_account import Account

from defipy import ExecuteScript
from web3scout import ABILoad, ConnectW3, EventType, JSONContract, Platform, RetrieveEvents

contract_dir = str(Path(__file__).resolve().parent)
rpc_url = "http://127.0.0.1:8545"

# Anvil's test accounts come from this phrase, which it prints when it starts.
# Everybody knows it, so never send anything of value to them.
TEST_MNEMONIC = "test test test test test test test test test test test junk"

# What Listing 8.12 prints in the book
BOOK_ADDRESS = "0xCd20645137D5bb3A15Fbbdb511C7EcE29475A999"


def open_connection():
    connect = ConnectW3(rpc_url)
    connect.apply()
    return connect


def start_anvil():
    """Start a node, unless there is one already."""
    for tool in ("forge", "anvil"):
        if shutil.which(tool) is None:
            sys.exit(f"Can't find {tool}. Install Foundry first: https://getfoundry.sh")

    connect = open_connection()
    node = None
    if not connect.is_connect():
        node = subprocess.Popen(["anvil", "--silent"])
        for _ in range(100):
            if connect.is_connect() or node.poll() is not None:
                break
            time.sleep(0.1)
        if not connect.is_connect():
            sys.exit("Anvil didn't start. Run `anvil` in another terminal to see why.")

    w3 = connect.get_w3()
    if w3.eth.chain_id != 31337:
        sys.exit(f"The node at {rpc_url} isn't a local Anvil node, so we stop here.")
    return node, w3.eth.block_number == 0


def deploy_pool():
    """Listings 8.10 to 8.12, as printed."""
    connect = open_connection()
    w3 = connect.get_w3()
    account = w3.eth.accounts[0]

    def deploy(platform, name, *args):
        contract = ABILoad(platform, name).apply(w3)
        tx = contract.constructor(*args).transact({"from": account})
        return w3.eth.wait_for_transaction_receipt(tx).contractAddress

    # Deploy the factory and two test tokens
    erc = (Platform.ERC, "ERC20MockDecimals")
    factory = deploy(Platform.SUSHI, JSONContract.UniswapV2Factory, account)
    token0 = deploy(*erc, "Token0", "TKN0", 10**24, 18)
    token1 = deploy(*erc, "Token1", "TKN1", 10**24, 18)

    # Pass the addresses and the signing key to the script
    os.environ["FACTORY"] = factory
    os.environ["TOKEN0"] = token0
    os.environ["TOKEN1"] = token1

    # Deploy the pool
    exe = ExecuteScript(contract_dir)
    exe.apply("script/DeployPool.s.sol", rpc_url, verbose=False, skip_sim=True)

    # Read the address of the new pool
    abi = ABILoad(Platform.SUSHI, JSONContract.UniswapV2Factory)
    return abi.apply(w3, factory).functions.getPair(token0, token1).call()


def deploy_toy_pool():
    """The same from the contracts in src/, and with liquidity in the pool."""
    saved = Path(contract_dir, "deployments", "toy-pool.json")
    saved.unlink(missing_ok=True)

    exe = ExecuteScript(contract_dir)
    exe.apply("script/DeployToyPool.s.sol", rpc_url, verbose=False, skip_sim=True)
    if not saved.exists():
        sys.exit("The toy pool wasn't deployed. To see why, run\n"
                 f"  forge script script/DeployToyPool.s.sol --rpc-url {rpc_url} --broadcast")
    return json.loads(saved.read_text())["pool"]


def read_reserves(pair_address):
    abi = ABILoad(Platform.AGNOSTIC, JSONContract.UniswapV2Pair)
    pair = abi.apply(open_connection().get_w3(), pair_address)
    return pair.functions.getReserves().call()[:2]


def show_reserves(pair_address):
    reserve0, reserve1 = read_reserves(pair_address)
    print(f"  Reserves: {reserve0 / 10**18:,.2f} of token0, {reserve1 / 10**18:,.2f} of token1")


def fetch_new_events(r_events, address, prev_block, event_type):
    """Listing 8.14, as printed."""
    latest = r_events.latest_block()
    raws = r_events.apply(event_type, address, start_block=prev_block + 1, end_block=latest)
    df = r_events.to_dataframe(raws)
    return df, latest


def watch_and_rebalance(pair_address):
    """Listings 8.13 to 8.15, on our own pool."""
    abi_loader = ABILoad(platform=Platform.AGNOSTIC, contract=JSONContract.UniswapV2Pair)
    r_events = RetrieveEvents(open_connection(), abi_loader)
    exe = ExecuteScript(contract_dir)
    prev_block = r_events.latest_block()

    # On Ethereum, other people trade. Here, we have to do it ourselves.
    exe.apply("script/Swap.s.sol", rpc_url, args=[int(pair_address, 16), 20_000 * 10**18],
              verbose=False, skip_sim=True)
    show_reserves(pair_address)

    # Fetch new Swap events
    swaps_df, last_checked = fetch_new_events(r_events, pair_address, prev_block, EventType.SWAP)

    # Filter for high-value trades (there may be no swaps at all)
    large_swaps = swaps_df
    if not swaps_df.empty:
        is_large = swaps_df["args"].apply(lambda d: d["amount1Out"] > 10 * 10**18)
        large_swaps = swaps_df[is_large]

    if not large_swaps.empty:
        print(f"  Detected {len(large_swaps)} large swap(s); rebalancing pool...")

        # Execute the rebalance script, passing the pool address as a number
        pool_arg = int(large_swaps["address"].iloc[0], 16)
        exe.apply("script/Rebalance.s.sol", rpc_url, args=[pool_arg], verbose=False, skip_sim=True)
        show_reserves(pair_address)


def main():
    node, is_fresh = start_anvil()
    # The scripts sign with Anvil's first test account
    Account.enable_unaudited_hdwallet_features()
    os.environ["PRIVATE_KEY"] = Account.from_mnemonic(TEST_MNEMONIC).key.hex()

    try:
        print("Listing 8.12: deploy a pool")
        pair = deploy_pool()
        print("  Pair deployed at:", pair)
        same = pair == BOOK_ADDRESS
        if not is_fresh:
            print("  (The node was in use already, so this can differ from the book.)")

        print("The same from src/, with a million of each token in the pool")
        pair = deploy_toy_pool()
        print("  Pair deployed at:", pair)
        show_reserves(pair)

        print("Listing 8.15: sell 20,000 of token0, and let the watcher find it")
        watch_and_rebalance(pair)
        reserve0, reserve1 = read_reserves(pair)
        balanced = reserve0 == reserve1 == 1_020_000 * 10**18
    finally:
        if node is not None:
            node.terminate()
            node.wait()

    if is_fresh and not same:
        sys.exit(f"The first address should have been {BOOK_ADDRESS}, as in the book.")
    if not balanced:
        sys.exit("The pool should have ended up with 1,020,000 of each token.")
    print("Done: everything came out as expected.")


if __name__ == "__main__":
    main()
