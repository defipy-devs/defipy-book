# The contracts behind chapter 8

This folder holds the contracts and scripts for chapter 8 of *DeFiPy v2: Python SDK for Agentic DeFi*. Everything runs on a local test chain on your own computer. You don't need an RPC endpoint, an account, or any funds.

[Install Foundry](#install-foundry) first. Then you can use the contracts in three ways:

- [Together with the chapter 8 notebook](#together-with-the-chapter-8-notebook): run Listings 8.10 to 8.15 yourself, step by step
- [All at once](#all-at-once): a Python script runs these listings, and checks the results
- [Without Python](#without-python): only the contracts

This is a complete [Foundry](https://getfoundry.sh) project, so you can also copy the folder and use it on its own.

## Install Foundry

Foundry compiles the contracts and runs the test chain. If `forge --version` prints a version, you have it already. If not, run these lines in a terminal on macOS:

```bash
curl -L https://foundry.paradigm.xyz | bash
echo 'export PATH="$PATH:$HOME/.foundry/bin"' >> ~/.zshrc
source ~/.zshrc
foundryup
```

On Linux, and in WSL on Windows, use `~/.bashrc` instead of `~/.zshrc`.

## Together with the chapter 8 notebook

The notebook deploys, watches, and rebalances, while a terminal plays the rest of the market. The notebook starts with a short version of these steps, too.

### 1. Install the Python packages

You need Python 3.10 or later. Open a terminal in the top folder of the book's repository, which is one up from this one:

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
```

All of the book's notebooks use this environment. If you have it already, you only need to activate it.

### 2. Start the test chain

Open a second terminal:

```bash
anvil
```

Leave it running. It lists ten test accounts and their private keys. Copy the first key, the one marked `(0)`. Everybody knows these keys, so never use them for anything of value.

### 3. Open the notebook

Go back to the first terminal, start Jupyter, and open `notebooks/chapter8.ipynb` in it:

```bash
jupyter lab
```

### 4. Deploy a pool: Listings 8.10 to 8.12

In Listing 8.12, replace `0x...[one of Anvil's test keys]...` with the key from step 2. This is the only thing that you have to change.

Run Listing 8.10, and then Listing 8.12. Listing 8.11 is in this folder already, as `script/DeployPool.s.sol`. You should see the address from the book:

```
Pair deployed at: 0xCd20645137D5bb3A15Fbbdb511C7EcE29475A999
```

### 5. Watch a pool and rebalance it: Listings 8.13 to 8.15

In the book, these listings watch a pool on Ethereum. In the notebook, they watch one on your test chain instead. Open a third terminal in this folder, and deploy a pool with a million of each token:

```bash
forge script script/DeployToyPool.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --skip-simulation
```

Then make a large trade, for the notebook to find. This sells 20,000 of the first token:

```bash
POOL=$(grep '"pool"' deployments/toy-pool.json | cut -d'"' -f4)
forge script script/Swap.s.sol $(cast to-dec $POOL) 20000000000000000000000 --sig 'run(uint256,uint256)' --rpc-url http://127.0.0.1:8545 --broadcast --skip-simulation
```

Run Listings 8.13, 8.14, and 8.15. Listing 8.15 takes the pool's address from `deployments/toy-pool.json`, finds the trade, and calls `script/Rebalance.s.sol`:

```
Detected 1 large swap(s); rebalancing pool...
```

To see what that did, ask the pool for its reserves in the third terminal:

```bash
cast call $POOL 'getReserves()(uint112,uint112,uint32)' --rpc-url http://127.0.0.1:8545
```

The first two lines are the reserves, with 18 decimals. After the trade, the pool held 1,020,000 and 980,450 tokens. Now it holds 1,020,000 of both:

```
1020000000000000000000000 [1.02e24]
1020000000000000000000000 [1.02e24]
```

To start over, stop Anvil with Ctrl+C, start it again, and go back to step 4. The chain is empty each time.

If you type the listings from the book instead, use the path of this folder as `contract_dir`.

### If something doesn't work

| What you see | What to do |
|:-------------|:-----------|
| `Connection refused` | Start Anvil (step 2) |
| `No such file or directory: 'forge'` | Jupyter was started before Foundry was on the path. Close it, and start it from a new terminal |
| `Pair deployed at: 0x0000000000000000000000000000000000000000` | The Solidity script stopped with an error, which is printed next to this line. Most likely, the private key in Listing 8.12 isn't right |
| Another address than the book's | The chain was in use already. Start over with a new one |
| No such file `toy-pool.json` | Deploy the pool first (step 5) |
| `arithmetic underflow or overflow` after Listing 8.15 | The key in Listing 8.12 isn't the first one. Only the first account has the tokens |
| Nothing after Listing 8.15 | There is no large trade yet, or you have started Anvil again since. Repeat the commands of step 5 |
| `Package 'py-evm' not found.` | Nothing. It comes from a package that `web3scout` loads, and doesn't matter here |

## All at once

`chapter8.py` runs Listings 8.10 to 8.15 without the notebook. It starts Anvil, checks the results, and stops Anvil again. In this folder:

```bash
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
python chapter8.py
```

If the environment of the notebooks is active, you only need the last line. You should see exactly this:

```
Listing 8.12: deploy a pool
  Pair deployed at: 0xCd20645137D5bb3A15Fbbdb511C7EcE29475A999
The same from src/, with a million of each token in the pool
  Pair deployed at: 0xd2a0d31311A38647c5ED160F9eA2f8b8166c67CB
  Reserves: 1,000,000.00 of token0, 1,000,000.00 of token1
Listing 8.15: sell 20,000 of token0, and let the watcher find it
  Reserves: 1,020,000.00 of token0, 980,449.83 of token1
  Detected 1 large swap(s); rebalancing pool...
  Reserves: 1,020,000.00 of token0, 1,020,000.00 of token1
Done: everything came out as expected.
```

The first address is the one in the book. A few lines about `py-evm` may come before all of this, and don't matter.

## Without Python

Start `anvil` in another terminal, and deploy the factory, two test tokens, and a pool with a million of each:

```bash
forge script script/DeployToyPool.s.sol --rpc-url http://127.0.0.1:8545 --broadcast --skip-simulation
```

This also saves the addresses in `deployments/toy-pool.json`. The other two scripts take the address of the pool as a number. The first one sells 20,000 of the first token, and the second one makes both sides of the pool equal again:

```bash
POOL=$(cast to-dec $(grep '"pool"' deployments/toy-pool.json | cut -d'"' -f4))
forge script script/Swap.s.sol $POOL 20000000000000000000000 --sig 'run(uint256,uint256)' --rpc-url http://127.0.0.1:8545 --broadcast --skip-simulation
forge script script/Rebalance.s.sol $POOL --sig 'run(uint256)' --rpc-url http://127.0.0.1:8545 --broadcast --skip-simulation
```

Keep `--skip-simulation`: it lets the node estimate the gas, and is what `skip_sim=True` does in Listing 8.12. Forge's own estimate assumes that no time passes between two transactions. In a real pool, it does, and the swap would run out of gas.

The tests don't need a node: `forge test`.

## What's in here

| File | What it does |
|:-----|:-------------|
| `chapter8.py` | Runs all of it, as in [All at once](#all-at-once) |
| `script/DeployPool.s.sol` | Listing 8.11, as printed, with comments added: creates a pool through a factory |
| `script/DeployToyPool.s.sol` | Deploys the factory, the tokens and the pool from `src/`, and funds the pool |
| `script/Swap.s.sol` | A large trade, for the event watcher to find |
| `script/Rebalance.s.sol` | The script that Listing 8.15 calls. The book leaves it to you, as it depends on your strategy. This is a simple one: it deposits what is missing on the short side of the pool |
| `src/UniswapV2Factory.sol`, `src/UniswapV2Pair.sol` | The Uniswap V2 factory and pool, ported to Solidity 0.8 |
| `src/TestToken.sol`, `src/ERC20.sol` | A test token that its owner can mint |
| `test/ToyPool.t.sol` | Tests of the pool and the scripts |
| `lib/forge-std` | Foundry's standard library, version 1.18.0 |

Listing 8.12 doesn't use the contracts in `src/`. It deploys the factory and the tokens that come with `web3scout`, which are already compiled. The ones in `src/` do the same, and you can read and change them.

## Versions

`foundry.toml` fixes the Solidity version (0.8.28) and the compiler settings, and `requirements.txt` the Python packages. With other versions, the second address can differ. Tested on macOS with Foundry 1.6 and 1.11, and Python 3.10, 3.12, and 3.14.

## Use it for learning only

These contracts haven't been audited. The scripts sign with the test keys that come with Anvil, and everybody knows those. Never use them with real funds, and never give these scripts a key that holds any. Except for `DeployPool.s.sol`, which is as printed in the book, the scripts refuse to run on anything but a local Anvil chain.

## License

Everything in this folder is under [GPL-3.0](LICENSE). This is the license of [Uniswap V2](https://github.com/Uniswap/v2-core), whose factory and pool are in `src/`, changed to compile with Solidity 0.8. Only `lib/forge-std` has its own: it comes from [Foundry](https://github.com/foundry-rs/forge-std), under MIT or Apache-2.0.

The rest of the book's repository is under Apache-2.0.
