// SPDX-License-Identifier: MIT
pragma solidity ^0.8.23;

import "forge-std/Test.sol";
import "../src/controllers/supply/AdaptiveSupply.sol";
import "../src/types/Types.sol";
import "v3-core/interfaces/IUniswapV3Pool.sol";

contract MockToken {
    uint8 public decimalsVal;
    constructor(uint8 d) { decimalsVal = d; }
    function decimals() external view returns (uint8) { return decimalsVal; }
}

contract MockPool {
    address public token1addr;
    constructor(address _token1) { token1addr = _token1; }
    function token1() external view returns (address) { return token1addr; }
}

contract MockVault {
    MockPool public poolRef;
    ProtocolParameters public params;

    constructor(MockPool _pool, ProtocolParameters memory _params) {
        poolRef = _pool;
        params = _params;
    }

    function pool() external view returns (IUniswapV3Pool) {
        return IUniswapV3Pool(address(poolRef));
    }

    function getProtocolParameters() external view returns (ProtocolParameters memory) {
        return params;
    }

    function callCompute(address adaptive, uint256 deltaSupply, uint256 timeElapsed, uint256 spotPrice, uint256 imv)
        external view returns (uint256, uint256)
    {
        return AdaptiveSupply(adaptive).computeMintAmount(deltaSupply, timeElapsed, spotPrice, imv);
    }
}

contract AdaptiveSupplyTest is Test {
    AdaptiveSupply adaptive;
    MockToken token;
    MockPool pool;
    MockVault vault;

    function setUp() public {
        adaptive = new AdaptiveSupply();
        token = new MockToken(18);
        pool = new MockPool(address(token));

        ProtocolParameters memory p;
        p.halfStep = 5e17; // 0.5 * 1e18
        p.halfStep = 5e17;
        p.shiftRatio = 1e18;
        p.slideRatio = 1e18;
        // other fields left zero/default

        vault = new MockVault(pool, p);
    }

    function testRevertsOnZeroTime() public {
        vm.expectRevert();
        vault.callCompute(address(adaptive), 1e18, 0, 2e18, 1e18);
    }

    function testRevertsOnZeroDelta() public {
        vm.expectRevert();
        vault.callCompute(address(adaptive), 0, 10, 2e18, 1e18);
    }

    function testRevertsOnZeroIMV() public {
        vm.expectRevert();
        vault.callCompute(address(adaptive), 1e18, 10, 2e18, 0);
    }

    function testComputeNominal() public {
        (uint256 mint, uint256 sigmoid) = vault.callCompute(address(adaptive), 1e18, 3600, 2e18, 1e18);
        assert(mint > 0);
        assert(sigmoid > 0);
    }
}
