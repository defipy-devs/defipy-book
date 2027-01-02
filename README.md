# 📘 DeFiPy v2: Python SDK for Agentic DeFi

**A quantitative and computational guide to decentralized finance using Python.**

*DeFiPy v2: Python SDK for Agentic DeFi* accompanies the open-source analytics framework [**DeFiPy**](https://defipy.org) and provides a structured, reproducible foundation for DeFi modeling, simulation, and risk analysis. It unifies the mathematical, programmatic, and architectural components of decentralized finance into an executable, open research framework.

---

## 🧭 Overview

This repository contains the **Jupyter notebooks** for the *DeFiPy TextBook* which is a comprehensive technical reference for the `defipy` ecosystem. The notebooks match the second edition of the book, and were run with **DeFiPy 2.4.0**. The repository also holds the **smart contracts** for chapter 8, in [`onchain-contracts`](onchain-contracts).

The book introduces:

- **DeFi architecture** – infrastructure, EVM/ABI/JSON-RPC connectivity  
- **AMM mathematics** – constant-product, Balancer, and StableSwap invariants  
- **Analytics and risk modeling** – impermanent loss, expected value, variance, stationarity  
- **Event-driven pipelines** – Web3-based feed handling via `web3.py` and `web3scout`  
- **State Twins** – in-memory copies of a pool that we can fork and trade against  
- **Agentic primitives** – pool analytics with typed results, for people and for agents  
- **MCP tools and agents** – giving language models exact math, with a person who approves each action  

> **Have the first edition?** Its nine notebooks are under the tag [`first-edition`](https://github.com/defipy-devs/defipy-book/tree/first-edition). Listing numbers differ between the two.

---

## 🧩 Ecosystem

**DeFiPy** is the root analytics package, composed of three major submodules:

| Module | Description |
|:-------|:-------------|
| [`uniswappy`](https://github.com/defipy-devs/uniswappy) | Uniswap-focused invariant and tick-math analytics |
| [`balancerpy`](https://github.com/defipy-devs/balancerpy) | Balancer-style multi-asset pool invariants and weighting logic |
| [`stableswappy`](https://github.com/defipy-devs/stableswappy) | Curve-style StableSwap invariant and slippage analysis |

DeFiPy integrates seamlessly with **[`web3scout`](https://github.com/defipy-devs/web3scout)**, which is a lightweight extension of `web3.py` that provides efficient on-chain data fetching and event monitoring for analytics pipelines.

---

## 💻 Companion Notebooks

There is one notebook per chapter, plus one for Appendix A. Each reproduces the code listings from the text, under the same listing numbers.

| Chapter | Notebook | Needs |
|:--------|:---------|:------|
| 1. Introduction | [`chapter1.ipynb`](notebooks/chapter1.ipynb) | core |
| 2. DeFiPy Architecture and Core Concepts | [`chapter2.ipynb`](notebooks/chapter2.ipynb) | core |
| 3. DeFi AMM Math | [`chapter3.ipynb`](notebooks/chapter3.ipynb) | core |
| 4. Simulating Trades with DeFiPy | [`chapter4.ipynb`](notebooks/chapter4.ipynb) | core |
| 5. Modeling Liquidity Pools | [`chapter5.ipynb`](notebooks/chapter5.ipynb) | core |
| 6. Yield and Risk Assessment | [`chapter6.ipynb`](notebooks/chapter6.ipynb) | core |
| 7. Liquidity Trees and the Dawn of AMM Nets | [`chapter7.ipynb`](notebooks/chapter7.ipynb) | core |
| 8. Harnessing Onchain Data with Web3scout | [`chapter8.ipynb`](notebooks/chapter8.ipynb) | `chain`; Foundry for listings 8.10 to 8.15, and an RPC endpoint for the others |
| 9. State Twins: In-Memory Pool Forks | [`chapter9.ipynb`](notebooks/chapter9.ipynb) | core; `chain` and an RPC endpoint for listing 9.10 |
| 10. Agentic Primitives: Analytics for Agents | [`chapter10.ipynb`](notebooks/chapter10.ipynb) | core |
| 11. MCP Tools: Giving Language Models Exact Math | [`chapter11.ipynb`](notebooks/chapter11.ipynb) | `mcp`; `chain` and an RPC endpoint for listing 11.14 |
| 12. Agents: From Answers to Approved Actions | [`chapter12.ipynb`](notebooks/chapter12.ipynb) | core; `chain` and an RPC endpoint for listing 12.10 |
| Appendix A. DeFiPy API Reference | [`appendixA.ipynb`](notebooks/appendixA.ipynb) | core |

The contracts in [`onchain-contracts`](onchain-contracts) run listings 8.10 to 8.15 on a local test chain, without an RPC endpoint. [Their README](onchain-contracts/README.md) shows how to use them together with the notebook.

In chapters 9, 11, and 12, the listing that needs an RPC endpoint is switched off. Add your endpoint and set `RUN_LIVE = True` to run it.

---

## 🚀 Installation

```bash
# Get the notebooks
git clone https://github.com/defipy-devs/defipy-book.git
cd defipy-book

# Create an environment, and install everything the notebooks need
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt

# Launch
jupyter lab
```

[`requirements.txt`](requirements.txt) lists the versions that the book was run with. Newer versions may print different numbers.

The notebooks marked *core* above also run without the extras:

```bash
pip install defipy==2.4.0 uniswappy==1.7.19 balancerpy==1.2.0 stableswappy==1.2.0 matplotlib jupyterlab
```

### Python version

DeFiPy requires **Python 3.10 or later**.

### System libraries for gmpy2

`defipy` depends on `gmpy2` for high-precision arithmetic in StableSwap math. On most computers, `pip` installs it together with the libraries that it needs, and you can skip this step. Only if `pip` fails while it builds `gmpy2`, install the GMP, MPFR, and MPC system libraries, and run `pip install` again:

**macOS (Homebrew):**
```bash
brew install gmp mpfr libmpc
```

**Linux (Debian / Ubuntu):**
```bash
sudo apt install libgmp-dev libmpfr-dev libmpc-dev
```

### Foundry for Chapter 8

Listings 8.10 to 8.15 deploy contracts on a test chain that runs on your own computer. For this, you need [Foundry](https://getfoundry.sh), which isn’t a Python package. [Here is how to install it](onchain-contracts/README.md#install-foundry). You can skip it if you don’t run these listings.

### Setting Your RPC Endpoint

To run the on-chain examples in this repository, except for listings 8.10 to 8.15, you’ll need a reliable Ethereum JSON-RPC endpoint. The easiest option is to create a free [Infura](https://www.infura.io/) account and generate a project endpoint. Infura provides HTTPS and WebSocket gateways to Ethereum (and other chains), and integrates seamlessly with Web3.py. 

To set one up you can visit [Infura](https://www.infura.io/); once you sign in:

* Create a new Web3 project
* Select Ethereum as the network
* Copy your HTTPS endpoint, which will look like:

```bash
https://mainnet.infura.io/v3/<API-KEY>
```

Put it in place of the same placeholder in the notebook. Keep your key out of any copy of the notebook that you share or commit.

---

## 📖 Citation

If you use this book or its code in your research or coursework, please cite:

```
Moore, I. (2027). DeFiPy v2: Python SDK for Agentic DeFi (2nd ed.).
DeFiPy.org, Apache-2.0.
```

---

## 🪶 License

Licensed under the **Apache License, Version 2.0** (the “License”); you may not use this file except in compliance with the License. You may obtain a copy at:

> http://www.apache.org/licenses/LICENSE-2.0

The folder [`onchain-contracts`](onchain-contracts) is under [GPL-3.0](onchain-contracts/LICENSE) instead, as it contains contracts of Uniswap V2.

All examples, text, and notebooks are distributed on an “AS IS” basis, without warranties or conditions of any kind.

---

## 🔗 Links

- 📚 [DeFiPy Documentation](https://defipy.org)  
- 💻 [DeFiPy GitHub](https://github.com/defipy-devs/defipy)  
- 🧮 [Companion Notebooks](https://github.com/defipy-devs/defipy-book)  
- ⚙️ [Web3Scout Extension](https://github.com/defipy-devs/web3scout)  

---

**© 2025–2027 defipy-devs / Ian Moore and contributors.**  
Building open, deterministic analytics for decentralized finance.
