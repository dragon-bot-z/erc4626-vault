// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test, console} from "forge-std/Test.sol";
import {Vault, IERC20} from "../src/Vault.sol";
import {YieldVault} from "../src/YieldVault.sol";
import {MockToken} from "../src/MockToken.sol";

contract VaultTest is Test {
    Vault public vault;
    YieldVault public yieldVault;
    MockToken public token;

    address public alice = address(0x1);
    address public bob = address(0x2);
    address public owner = address(this);

    function setUp() public {
        token = new MockToken("Mock USDC", "USDC");
        vault = new Vault(IERC20(address(token)), "Vault USDC", "vUSDC");
        yieldVault = new YieldVault(IERC20(address(token)), "Yield USDC", "yUSDC", 500); // 5% APY

        // Give users some tokens
        token.mint(alice, 10000e18);
        token.mint(bob, 10000e18);
        token.mint(owner, 10000e18);

        // Approve vault
        vm.prank(alice);
        token.approve(address(vault), type(uint256).max);
        vm.prank(bob);
        token.approve(address(vault), type(uint256).max);
        vm.prank(alice);
        token.approve(address(yieldVault), type(uint256).max);
        vm.prank(bob);
        token.approve(address(yieldVault), type(uint256).max);
        token.approve(address(yieldVault), type(uint256).max);
    }

    /*//////////////////////////////////////////////////////////////
                            BASIC DEPOSIT
    //////////////////////////////////////////////////////////////*/

    function testDeposit() public {
        vm.prank(alice);
        uint256 shares = vault.deposit(1000e18, alice);

        assertEq(shares, 1000e18, "First deposit: 1:1 shares");
        assertEq(vault.balanceOf(alice), 1000e18);
        assertEq(vault.totalAssets(), 1000e18);
    }

    function testDepositMultipleUsers() public {
        // Alice deposits first
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        // Bob deposits same amount
        vm.prank(bob);
        uint256 bobShares = vault.deposit(1000e18, bob);

        assertEq(bobShares, 1000e18, "Same share ratio");
        assertEq(vault.totalAssets(), 2000e18);
        assertEq(vault.totalSupply(), 2000e18);
    }

    function testDepositToOther() public {
        // Alice deposits, Bob receives shares
        vm.prank(alice);
        vault.deposit(1000e18, bob);

        assertEq(vault.balanceOf(alice), 0);
        assertEq(vault.balanceOf(bob), 1000e18);
    }

    /*//////////////////////////////////////////////////////////////
                            BASIC WITHDRAW
    //////////////////////////////////////////////////////////////*/

    function testWithdraw() public {
        vm.startPrank(alice);
        vault.deposit(1000e18, alice);

        uint256 shares = vault.withdraw(500e18, alice, alice);
        vm.stopPrank();

        assertEq(shares, 500e18);
        assertEq(vault.balanceOf(alice), 500e18);
        assertEq(token.balanceOf(alice), 9500e18);
    }

    function testWithdrawAll() public {
        vm.startPrank(alice);
        vault.deposit(1000e18, alice);
        vault.withdraw(1000e18, alice, alice);
        vm.stopPrank();

        assertEq(vault.balanceOf(alice), 0);
        assertEq(vault.totalAssets(), 0);
    }

    /*//////////////////////////////////////////////////////////////
                            MINT/REDEEM
    //////////////////////////////////////////////////////////////*/

    function testMint() public {
        vm.prank(alice);
        uint256 assets = vault.mint(1000e18, alice);

        assertEq(assets, 1000e18, "First mint: 1:1 ratio");
        assertEq(vault.balanceOf(alice), 1000e18);
    }

    function testRedeem() public {
        vm.startPrank(alice);
        vault.deposit(1000e18, alice);

        uint256 assets = vault.redeem(500e18, alice, alice);
        vm.stopPrank();

        assertEq(assets, 500e18);
        assertEq(vault.balanceOf(alice), 500e18);
    }

    /*//////////////////////////////////////////////////////////////
                         YIELD SCENARIOS
    //////////////////////////////////////////////////////////////*/

    function testYieldIncreasesSharePrice() public {
        // Alice deposits
        vm.prank(alice);
        yieldVault.deposit(1000e18, alice);

        uint256 priceBefore = yieldVault.sharePrice();

        // Simulate yield: inject 100 tokens
        yieldVault.accrueYield(100e18);

        uint256 priceAfter = yieldVault.sharePrice();

        assertGt(priceAfter, priceBefore, "Share price increased");
        assertEq(yieldVault.totalAssets(), 1100e18);
    }

    function testYieldDistributedProportionally() public {
        // Alice and Bob both deposit
        vm.prank(alice);
        yieldVault.deposit(1000e18, alice);
        vm.prank(bob);
        yieldVault.deposit(1000e18, bob);

        // Inject 200 yield (100 each)
        yieldVault.accrueYield(200e18);

        // Alice withdraws (withdraw by asset amount, not redeem by shares)
        vm.prank(alice);
        uint256 aliceShares = yieldVault.withdraw(1100e18, alice, alice);

        // Bob withdraws
        vm.prank(bob);
        uint256 bobShares = yieldVault.withdraw(1100e18, bob, bob);

        assertEq(token.balanceOf(alice), 10100e18, "Alice gets principal + yield");
        assertEq(token.balanceOf(bob), 10100e18, "Bob gets principal + yield");
    }

    function testLateDepositorGetsNoBackYield() public {
        // Alice deposits early
        vm.prank(alice);
        yieldVault.deposit(1000e18, alice);

        // Yield accrues
        yieldVault.accrueYield(100e18);

        // Bob deposits after yield
        vm.prank(bob);
        uint256 bobShares = yieldVault.deposit(1000e18, bob);

        // Bob should get fewer shares (price is higher)
        assertLt(bobShares, 1000e18, "Bob gets fewer shares");

        // Alice should have more value
        uint256 aliceValue = yieldVault.convertToAssets(yieldVault.balanceOf(alice));
        uint256 bobValue = yieldVault.convertToAssets(yieldVault.balanceOf(bob));

        assertGt(aliceValue, bobValue, "Alice has more value");
    }

    /*//////////////////////////////////////////////////////////////
                            ALLOWANCES
    //////////////////////////////////////////////////////////////*/

    function testWithdrawWithAllowance() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        // Alice approves Bob
        vm.prank(alice);
        vault.approve(bob, 500e18);

        // Bob withdraws from Alice's position
        vm.prank(bob);
        vault.withdraw(500e18, bob, alice);

        assertEq(token.balanceOf(bob), 10500e18);
        assertEq(vault.balanceOf(alice), 500e18);
    }

    function testWithdrawFailsWithoutAllowance() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        vm.prank(bob);
        vm.expectRevert(Vault.InsufficientAllowance.selector);
        vault.withdraw(500e18, bob, alice);
    }

    /*//////////////////////////////////////////////////////////////
                            PREVIEW/MAX
    //////////////////////////////////////////////////////////////*/

    function testPreviewFunctions() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        assertEq(vault.previewDeposit(100e18), 100e18);
        assertEq(vault.previewMint(100e18), 100e18);
        assertEq(vault.previewWithdraw(100e18), 100e18);
        assertEq(vault.previewRedeem(100e18), 100e18);
    }

    function testMaxFunctions() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        assertEq(vault.maxDeposit(alice), type(uint256).max);
        assertEq(vault.maxMint(alice), type(uint256).max);
        assertEq(vault.maxWithdraw(alice), 1000e18);
        assertEq(vault.maxRedeem(alice), 1000e18);
    }

    /*//////////////////////////////////////////////////////////////
                            ERC20 BEHAVIOR
    //////////////////////////////////////////////////////////////*/

    function testShareTransfer() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        vm.prank(alice);
        vault.transfer(bob, 500e18);

        assertEq(vault.balanceOf(alice), 500e18);
        assertEq(vault.balanceOf(bob), 500e18);
    }

    function testShareTransferFrom() public {
        vm.prank(alice);
        vault.deposit(1000e18, alice);

        vm.prank(alice);
        vault.approve(bob, 500e18);

        vm.prank(bob);
        vault.transferFrom(alice, bob, 500e18);

        assertEq(vault.balanceOf(alice), 500e18);
        assertEq(vault.balanceOf(bob), 500e18);
    }

    /*//////////////////////////////////////////////////////////////
                            EDGE CASES
    //////////////////////////////////////////////////////////////*/

    function testZeroDeposit() public {
        vm.prank(alice);
        vm.expectRevert(Vault.ZeroShares.selector);
        vault.deposit(0, alice);
    }

    function testConversionWithZeroSupply() public {
        assertEq(vault.convertToShares(100e18), 100e18);
        assertEq(vault.convertToAssets(100e18), 100e18);
    }

    /*//////////////////////////////////////////////////////////////
                            FUZZ TESTS
    //////////////////////////////////////////////////////////////*/

    function testFuzzDeposit(uint256 amount) public {
        amount = bound(amount, 1, 1000e18);

        vm.prank(alice);
        uint256 shares = vault.deposit(amount, alice);

        assertEq(shares, amount); // First deposit: 1:1
        assertEq(vault.balanceOf(alice), shares);
    }

    function testFuzzDepositWithdraw(uint256 depositAmount, uint256 withdrawAmount) public {
        depositAmount = bound(depositAmount, 1, 1000e18);
        withdrawAmount = bound(withdrawAmount, 1, depositAmount);

        vm.startPrank(alice);
        vault.deposit(depositAmount, alice);
        vault.withdraw(withdrawAmount, alice, alice);
        vm.stopPrank();

        assertEq(vault.totalAssets(), depositAmount - withdrawAmount);
    }
}
