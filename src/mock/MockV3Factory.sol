// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

contract MockV3Pool {
    address public immutable token0;
    address public immutable token1;
    uint24 public immutable fee;
    int24 public immutable tickSpacing;

    uint160 private _sqrtPriceX96;
    int24 private _tick;
    bool private _initialized;

    struct Position {
        uint128 liquidity;
        uint256 feeGrowthInside0LastX128;
        uint256 feeGrowthInside1LastX128;
        uint128 tokensOwed0;
        uint128 tokensOwed1;
    }

    mapping(bytes32 => Position) private _positions;

    constructor(address _token0, address _token1, uint24 _fee, int24 _tickSpacing) {
        token0 = _token0;
        token1 = _token1;
        fee = _fee;
        tickSpacing = _tickSpacing;
    }

    function initialize(uint160 sqrtPriceX96) external {
        require(!_initialized, "already init");
        require(sqrtPriceX96 > 0, "bad price");
        _initialized = true;
        _sqrtPriceX96 = sqrtPriceX96;
        _tick = 0;
    }

    function slot0()
        external
        view
        returns (
            uint160 sqrtPriceX96,
            int24 tick,
            uint16 observationIndex,
            uint16 observationCardinality,
            uint16 observationCardinalityNext,
            uint8 feeProtocol,
            bool unlocked
        )
    {
        return (_sqrtPriceX96, _tick, 0, 0, 0, 0, true);
    }

    function positions(bytes32 key)
        external
        view
        returns (
            uint128 liquidity,
            uint256 feeGrowthInside0LastX128,
            uint256 feeGrowthInside1LastX128,
            uint128 tokensOwed0,
            uint128 tokensOwed1
        )
    {
        Position memory p = _positions[key];
        return (p.liquidity, p.feeGrowthInside0LastX128, p.feeGrowthInside1LastX128, p.tokensOwed0, p.tokensOwed1);
    }

    function mint(address recipient, int24 tickLower, int24 tickUpper, uint128 amount, bytes calldata)
        external
        returns (uint256 amount0, uint256 amount1)
    {
        bytes32 key = keccak256(abi.encodePacked(recipient, tickLower, tickUpper));
        _positions[key].liquidity += amount;
        return (0, 0);
    }

    function burn(int24 tickLower, int24 tickUpper, uint128 amount)
        external
        returns (uint256 amount0, uint256 amount1)
    {
        bytes32 key = keccak256(abi.encodePacked(msg.sender, tickLower, tickUpper));
        uint128 current = _positions[key].liquidity;
        if (amount > current) {
            _positions[key].liquidity = 0;
        } else {
            _positions[key].liquidity = current - amount;
        }
        return (0, 0);
    }

    function collect(address, int24, int24, uint128, uint128) external pure returns (uint128 amount0, uint128 amount1) {
        return (0, 0);
    }

    function swap(address, bool zeroForOne, int256 amountSpecified, uint160, bytes calldata)
        external
        pure
        returns (int256 amount0, int256 amount1)
    {
        if (amountSpecified == 0) return (0, 0);
        if (zeroForOne) {
            return (amountSpecified, -amountSpecified);
        }
        return (-amountSpecified, amountSpecified);
    }
}

contract MockV3Factory {
    mapping(bytes32 => address) private _pools;

    function getPool(address tokenA, address tokenB, uint24 fee) external view returns (address pool) {
        (address token0, address token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        return _pools[keccak256(abi.encodePacked(token0, token1, fee))];
    }

    function createPool(address tokenA, address tokenB, uint24 fee) external returns (address pool) {
        require(tokenA != tokenB, "same token");
        (address token0, address token1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        bytes32 key = keccak256(abi.encodePacked(token0, token1, fee));
        require(_pools[key] == address(0), "pool exists");

        int24 spacing = _tickSpacingForFee(fee);
        pool = address(new MockV3Pool(token0, token1, fee, spacing));
        _pools[key] = pool;
    }

    function _tickSpacingForFee(uint24 fee) internal pure returns (int24) {
        if (fee == 100) return 1;
        if (fee == 500) return 10;
        if (fee == 3000) return 60;
        if (fee == 10000) return 200;
        return 60;
    }
}
