// SPDX-License-Identifier: GPL-3.0-or-later
pragma solidity ^0.8.0;

import "./ERC20.sol";

/// @title A Uniswap V2 pool, for learning
/// @notice It holds two tokens, and trades one for the other at the price that follows from x * y = k (chapter 3). The
/// pool is also a token itself: the LP token, which its liquidity providers get for their share.
///
/// The pool never collects any tokens. You send them first, and then call mint, burn, or swap. The pool keeps a record
/// of what it should hold, which is called its reserves. Whatever it holds beyond that is what you have sent. For burn,
/// you send LP tokens, and the pool counts how many of them it holds.
///
/// This is UniswapV2Pair.sol from https://github.com/Uniswap/v2-core, with its two libraries, changed in December 2026
/// to compile with Solidity 0.8. It pays the same amounts and emits the same events. What differs: Solidity itself now
/// stops on an overflow, instead of SafeMath, and the LP token is our own ERC20.sol, which leaves out approvals by
/// signature (permit). Use it on a local test chain only.
/// @dev The comments with three slashes are ours. All others are Uniswap's.
contract UniswapV2Pair is ERC20 {
    using UQ112x112 for uint224;

    /// @notice At the first deposit, this many LP units go to nobody, so that the pool never runs empty again
    uint public constant MINIMUM_LIQUIDITY = 10**3;

    /// @dev The first four bytes of a call to the transfer function of a token
    bytes4 private constant SELECTOR = bytes4(keccak256(bytes('transfer(address,uint256)')));

    /// @notice The factory that has created this pool
    address public factory;

    /// @notice The first token, which is the one with the lower address
    address public token0;

    /// @notice The second token
    address public token1;

    /// @dev How much of token0 the pool has on record
    uint112 private reserve0;           // uses single storage slot, accessible via getReserves

    /// @dev How much of token1 the pool has on record
    uint112 private reserve1;           // uses single storage slot, accessible via getReserves

    /// @dev When the reserves were last recorded
    uint32  private blockTimestampLast; // uses single storage slot, accessible via getReserves

    /// @notice The price of token0 in token1, added up second by second, with 112 binary digits after the point. The
    /// difference between two points in time, divided by the seconds in between, is the average price.
    uint public price0CumulativeLast;

    /// @notice The same for the price of token1 in token0
    uint public price1CumulativeLast;

    /// @notice The product of the reserves after the last deposit or withdrawal. The pool only keeps it while the
    /// protocol fee is on.
    uint public kLast; // reserve0 * reserve1, as of immediately after the most recent liquidity event

    /// @dev 1 if the pool is free, and 0 while a call is running
    uint private unlocked = 1;

    /// @dev Stops others, such as a token or a receiver, from calling the pool again before it has finished
    modifier lock() {
        require(unlocked == 1, 'UniswapV2: LOCKED');
        unlocked = 0;
        _;
        unlocked = 1;
    }

    /// @notice What the pool has on record
    /// @return _reserve0 The reserve of token0
    /// @return _reserve1 The reserve of token1
    /// @return _blockTimestampLast When the reserves were last recorded, as a Unix time
    function getReserves() public view returns (uint112 _reserve0, uint112 _reserve1, uint32 _blockTimestampLast) {
        _reserve0 = reserve0;
        _reserve1 = reserve1;
        _blockTimestampLast = blockTimestampLast;
    }

    /// @dev Sends tokens, and stops if this fails. It also accepts tokens whose transfer function returns nothing.
    /// @param token The token
    /// @param to The account that it goes to
    /// @param value The amount
    function _safeTransfer(address token, address to, uint value) private {
        (bool success, bytes memory data) = token.call(abi.encodeWithSelector(SELECTOR, to, value));
        require(success && (data.length == 0 || abi.decode(data, (bool))), 'UniswapV2: TRANSFER_FAILED');
    }

    /// @notice Somebody has added liquidity
    /// @param sender The account that has called mint
    /// @param amount0 How much of token0 has come in
    /// @param amount1 How much of token1 has come in
    event Mint(address indexed sender, uint amount0, uint amount1);

    /// @notice Somebody has removed liquidity
    /// @param sender The account that has called burn
    /// @param amount0 How much of token0 has gone out
    /// @param amount1 How much of token1 has gone out
    /// @param to The account that has received both
    event Burn(address indexed sender, uint amount0, uint amount1, address indexed to);

    /// @notice Somebody has made a trade. Listings 8.8, 8.15, and 8.16 look for this event.
    /// @param sender The account that has called swap
    /// @param amount0In How much of token0 has come in, including the fee
    /// @param amount1In How much of token1 has come in, including the fee
    /// @param amount0Out How much of token0 has gone out
    /// @param amount1Out How much of token1 has gone out
    /// @param to The account that has received the payment
    event Swap(
        address indexed sender,
        uint amount0In,
        uint amount1In,
        uint amount0Out,
        uint amount1Out,
        address indexed to
    );

    /// @notice The pool has recorded its reserves. This event comes right before each Mint, Burn, and Swap.
    /// @param reserve0 The new reserve of token0
    /// @param reserve1 The new reserve of token1
    event Sync(uint112 reserve0, uint112 reserve1);

    /// @notice The caller is the factory. It passes on the two tokens right afterwards, with initialize.
    constructor() ERC20("Uniswap V2", "UNI-V2") {
        factory = msg.sender;
    }

    // called once by the factory at time of deployment
    /// @notice Tells the pool which tokens it holds
    /// @param _token0 The token with the lower address
    /// @param _token1 The token with the higher address
    function initialize(address _token0, address _token1) external {
        require(msg.sender == factory, 'UniswapV2: FORBIDDEN'); // sufficient check
        token0 = _token0;
        token1 = _token1;
    }

    // update reserves and, on the first call per block, price accumulators
    /// @dev Sets the reserves to what the pool holds now, and adds to the running totals of both prices
    /// @param balance0 How much of token0 the pool holds now
    /// @param balance1 How much of token1 the pool holds now
    /// @param _reserve0 The reserve of token0 so far
    /// @param _reserve1 The reserve of token1 so far
    function _update(uint balance0, uint balance1, uint112 _reserve0, uint112 _reserve1) private {
        require(balance0 <= type(uint112).max && balance1 <= type(uint112).max, 'UniswapV2: OVERFLOW');
        uint32 blockTimestamp = uint32(block.timestamp % 2**32);
        unchecked {
            uint32 timeElapsed = blockTimestamp - blockTimestampLast; // overflow is desired
            if (timeElapsed > 0 && _reserve0 != 0 && _reserve1 != 0) {
                // * never overflows, and + overflow is desired
                price0CumulativeLast += uint(UQ112x112.encode(_reserve1).uqdiv(_reserve0)) * timeElapsed;
                price1CumulativeLast += uint(UQ112x112.encode(_reserve0).uqdiv(_reserve1)) * timeElapsed;
            }
        }
        reserve0 = uint112(balance0);
        reserve1 = uint112(balance1);
        blockTimestampLast = blockTimestamp;
        emit Sync(reserve0, reserve1);
    }

    // if fee is on, mint liquidity equivalent to 1/6th of the growth in sqrt(k)
    /// @dev The protocol gets its fee in LP tokens, whenever somebody adds or removes liquidity
    /// @param _reserve0 The reserve of token0
    /// @param _reserve1 The reserve of token1
    /// @return feeOn Whether the protocol fee is on. In the toy example, it is off.
    function _mintFee(uint112 _reserve0, uint112 _reserve1) private returns (bool feeOn) {
        address feeTo = IUniswapV2Factory(factory).feeTo();
        feeOn = feeTo != address(0);
        uint _kLast = kLast; // gas savings
        if (feeOn) {
            if (_kLast != 0) {
                uint rootK = Math.sqrt(uint(_reserve0) * _reserve1);
                uint rootKLast = Math.sqrt(_kLast);
                if (rootK > rootKLast) {
                    uint numerator = totalSupply * (rootK - rootKLast);
                    uint denominator = rootK * 5 + rootKLast;
                    uint liquidity = numerator / denominator;
                    if (liquidity > 0) _mint(feeTo, liquidity);
                }
            }
        } else if (_kLast != 0) {
            kLast = 0;
        }
    }

    // this low-level function should be called from a contract which performs important safety checks
    /// @notice Adds liquidity. Send both tokens to the pool first, and then call this function.
    /// @dev The first deposit sets the price, and gets the square root of amount0 * amount1. All others get LP tokens
    /// in proportion to what they add to the reserves. If the two sides don't match, the smaller share counts.
    /// @param to The account that gets the LP tokens
    /// @return liquidity The amount of LP tokens
    function mint(address to) external lock returns (uint liquidity) {
        (uint112 _reserve0, uint112 _reserve1,) = getReserves(); // gas savings
        uint balance0 = ERC20(token0).balanceOf(address(this));
        uint balance1 = ERC20(token1).balanceOf(address(this));
        uint amount0 = balance0 - _reserve0;
        uint amount1 = balance1 - _reserve1;

        bool feeOn = _mintFee(_reserve0, _reserve1);
        uint _totalSupply = totalSupply; // gas savings, must be defined here since totalSupply can update in _mintFee
        if (_totalSupply == 0) {
            liquidity = Math.sqrt(amount0 * amount1) - MINIMUM_LIQUIDITY;
            _mint(address(0), MINIMUM_LIQUIDITY); // permanently lock the first MINIMUM_LIQUIDITY tokens
        } else {
            liquidity = Math.min(amount0 * _totalSupply / _reserve0, amount1 * _totalSupply / _reserve1);
        }
        require(liquidity > 0, 'UniswapV2: INSUFFICIENT_LIQUIDITY_MINTED');
        _mint(to, liquidity);

        _update(balance0, balance1, _reserve0, _reserve1);
        if (feeOn) kLast = uint(reserve0) * reserve1; // reserve0 and reserve1 are up-to-date
        emit Mint(msg.sender, amount0, amount1);
    }

    // this low-level function should be called from a contract which performs important safety checks
    /// @notice Removes liquidity. Send LP tokens to the pool first, and then call this function.
    /// @param to The account that gets both tokens
    /// @return amount0 How much of token0 it gets
    /// @return amount1 How much of token1 it gets
    function burn(address to) external lock returns (uint amount0, uint amount1) {
        (uint112 _reserve0, uint112 _reserve1,) = getReserves(); // gas savings
        address _token0 = token0;                                // gas savings
        address _token1 = token1;                                // gas savings
        uint balance0 = ERC20(_token0).balanceOf(address(this));
        uint balance1 = ERC20(_token1).balanceOf(address(this));
        uint liquidity = balanceOf[address(this)];

        bool feeOn = _mintFee(_reserve0, _reserve1);
        uint _totalSupply = totalSupply; // gas savings, must be defined here since totalSupply can update in _mintFee
        amount0 = liquidity * balance0 / _totalSupply; // using balances ensures pro-rata distribution
        amount1 = liquidity * balance1 / _totalSupply; // using balances ensures pro-rata distribution
        require(amount0 > 0 && amount1 > 0, 'UniswapV2: INSUFFICIENT_LIQUIDITY_BURNED');
        _burn(address(this), liquidity);
        _safeTransfer(_token0, to, amount0);
        _safeTransfer(_token1, to, amount1);
        balance0 = ERC20(_token0).balanceOf(address(this));
        balance1 = ERC20(_token1).balanceOf(address(this));

        _update(balance0, balance1, _reserve0, _reserve1);
        if (feeOn) kLast = uint(reserve0) * reserve1; // reserve0 and reserve1 are up-to-date
        emit Burn(msg.sender, amount0, amount1, to);
    }

    // this low-level function should be called from a contract which performs important safety checks
    /// @notice Makes a trade. Send the token that you sell to the pool first, and then ask for what you want.
    /// @dev The pool agrees if x * y doesn't fall. The fee is 0.3% of what comes in, and doesn't count for this. If you
    /// ask for too much, the call fails with 'UniswapV2: K'. To find out how much you can get, see _getAmountOut in
    /// LocalScript.sol.
    /// @param amount0Out How much of token0 you want
    /// @param amount1Out How much of token1 you want
    /// @param to The account that gets it
    /// @param data Empty for a normal trade. With anything else, the contract at "to" gets the tokens first, and has to
    /// pay for them before the call ends (a flash swap).
    function swap(uint amount0Out, uint amount1Out, address to, bytes calldata data) external lock {
        require(amount0Out > 0 || amount1Out > 0, 'UniswapV2: INSUFFICIENT_OUTPUT_AMOUNT');
        (uint112 _reserve0, uint112 _reserve1,) = getReserves(); // gas savings
        require(amount0Out < _reserve0 && amount1Out < _reserve1, 'UniswapV2: INSUFFICIENT_LIQUIDITY');

        uint balance0;
        uint balance1;
        { // scope for _token{0,1}, avoids stack too deep errors
        address _token0 = token0;
        address _token1 = token1;
        require(to != _token0 && to != _token1, 'UniswapV2: INVALID_TO');
        if (amount0Out > 0) _safeTransfer(_token0, to, amount0Out); // optimistically transfer tokens
        if (amount1Out > 0) _safeTransfer(_token1, to, amount1Out); // optimistically transfer tokens
        if (data.length > 0) IUniswapV2Callee(to).uniswapV2Call(msg.sender, amount0Out, amount1Out, data);
        balance0 = ERC20(_token0).balanceOf(address(this));
        balance1 = ERC20(_token1).balanceOf(address(this));
        }
        uint amount0In = balance0 > _reserve0 - amount0Out ? balance0 - (_reserve0 - amount0Out) : 0;
        uint amount1In = balance1 > _reserve1 - amount1Out ? balance1 - (_reserve1 - amount1Out) : 0;
        require(amount0In > 0 || amount1In > 0, 'UniswapV2: INSUFFICIENT_INPUT_AMOUNT');
        { // scope for reserve{0,1}Adjusted, avoids stack too deep errors
        uint balance0Adjusted = balance0 * 1000 - amount0In * 3;
        uint balance1Adjusted = balance1 * 1000 - amount1In * 3;
        require(balance0Adjusted * balance1Adjusted >= uint(_reserve0) * _reserve1 * 1000**2, 'UniswapV2: K');
        }

        _update(balance0, balance1, _reserve0, _reserve1);
        emit Swap(msg.sender, amount0In, amount1In, amount0Out, amount1Out, to);
    }

    // force balances to match reserves
    /// @notice Sends away whatever the pool holds beyond its reserves
    /// @param to The account that gets it
    function skim(address to) external lock {
        address _token0 = token0; // gas savings
        address _token1 = token1; // gas savings
        _safeTransfer(_token0, to, ERC20(_token0).balanceOf(address(this)) - reserve0);
        _safeTransfer(_token1, to, ERC20(_token1).balanceOf(address(this)) - reserve1);
    }

    // force reserves to match balances
    /// @notice Sets the reserves to what the pool holds, without a deposit or a trade
    function sync() external lock {
        _update(ERC20(token0).balanceOf(address(this)), ERC20(token1).balanceOf(address(this)), reserve0, reserve1);
    }
}

/// @title What the pool asks its factory
interface IUniswapV2Factory {
    /// @notice Says who gets the protocol fee
    /// @return The account, or the zero address if the fee is off
    function feeTo() external view returns (address);
}

/// @title What a contract needs to take part in a flash swap
interface IUniswapV2Callee {
    /// @notice The pool calls this function after it has sent the tokens. This is the place to pay for them.
    /// @param sender The account that has called swap
    /// @param amount0 How much of token0 the pool has sent
    /// @param amount1 How much of token1 the pool has sent
    /// @param data What the caller has passed to swap
    function uniswapV2Call(address sender, uint amount0, uint amount1, bytes calldata data) external;
}

// a library for performing various math operations

/// @title Two functions that Solidity itself doesn't have
library Math {
    /// @dev The smaller one of two numbers
    /// @param x One number
    /// @param y The other number
    /// @return z The smaller one
    function min(uint x, uint y) internal pure returns (uint z) {
        z = x < y ? x : y;
    }

    // babylonian method (https://en.wikipedia.org/wiki/Methods_of_computing_square_roots#Babylonian_method)
    /// @dev The square root, rounded down
    /// @param y The number
    /// @return z Its square root
    function sqrt(uint y) internal pure returns (uint z) {
        if (y > 3) {
            z = y;
            uint x = y / 2 + 1;
            while (x < z) {
                z = x;
                x = (y / x + x) / 2;
            }
        } else if (y != 0) {
            z = 1;
        }
    }
}

// a library for handling binary fixed point numbers (https://en.wikipedia.org/wiki/Q_(number_format))

// range: [0, 2**112 - 1]
// resolution: 1 / 2**112

/// @title Numbers with 112 binary digits before the point, and 112 after it
library UQ112x112 {
    /// @dev The number 1 in this format
    uint224 constant Q112 = 2**112;

    // encode a uint112 as a UQ112x112
    /// @dev Writes a whole number in this format
    /// @param y The number
    /// @return z The same number in this format
    function encode(uint112 y) internal pure returns (uint224 z) {
        z = uint224(y) * Q112; // never overflows
    }

    // divide a UQ112x112 by a uint112, returning a UQ112x112
    /// @dev Divides a number in this format by a whole number
    /// @param x The number to divide, in this format
    /// @param y The number to divide by, which is a whole number
    /// @return z The result in this format, rounded down
    function uqdiv(uint224 x, uint112 y) internal pure returns (uint224 z) {
        z = x / uint224(y);
    }
}
