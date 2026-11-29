// SPDX-License-Identifier: MIT
pragma solidity 0.8.30;

import {Test} from "forge-std/Test.sol";
import {EnergyXLedger} from "../src/EnergyXLedger.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

contract EnergyXLedgerTest is Test {
    event Anchored(bytes32 digest, uint256 at);

    EnergyXLedger ledger;
    address alice = address(0xA11CE);
    address bob = address(0xB0B);

    function setUp() public {
        ledger = new EnergyXLedger();
    }

    function test_owner_mints_and_balance_is_correct() public {
        ledger.mint(alice, 7, 1500);
        assertEq(ledger.balanceOf(alice, 7), 1500);
    }

    function test_non_owner_mint_reverts() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        ledger.mint(alice, 7, 1);
    }

    function test_transfer_reverts() public {
        ledger.mint(alice, 7, 100);
        vm.prank(alice);
        vm.expectRevert(EnergyXLedger.NonTransferable.selector);
        ledger.safeTransferFrom(alice, bob, 7, 10, "");
    }

    function test_anchor_emits_event() public {
        bytes32 digest = keccak256("hour-record");
        vm.expectEmit(false, false, false, true);
        emit Anchored(digest, block.timestamp);
        ledger.anchor(digest);
    }

    function test_non_owner_anchor_reverts() public {
        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, alice));
        ledger.anchor(bytes32(uint256(1)));
    }

    function test_selectors_equal_readme_constants() public {
        string memory readme = vm.readFile("README.md");
        assertEq(EnergyXLedger.mint.selector, bytes4(0x156e29f6));
        assertEq(EnergyXLedger.anchor.selector, bytes4(0xeecdf927));
        assertTrue(vm.contains(readme, "0x156e29f6"));
        assertTrue(vm.contains(readme, "0xeecdf927"));
    }
}
