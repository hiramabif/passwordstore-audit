// SPDX-License-Identifier: MIT
pragma solidity >= 0.8.18;

import {Test, console} from "forge-std/Test.sol";
import {PasswordStore} from "../src/PasswordStore.sol";
import {DeployPasswordStore} from "../script/DeployPasswordStore.s.sol";

contract PasswordStoreTest is Test {
    PasswordStore public passwordStore;
    DeployPasswordStore public deployer;
    address public owner;

    function setUp() public {
        deployer = new DeployPasswordStore();
        passwordStore = deployer.run();
        owner = msg.sender;
    }

    function test_owner_can_set_password() public {
        vm.startPrank(owner);
        string memory expectedPassword = "myNewPassword";
        passwordStore.setPassword(expectedPassword);
        string memory actualPassword = passwordStore.getPassword();
        assertEq(actualPassword, expectedPassword);
    }

    function test_non_owner_reading_password_reverts() public {
        vm.startPrank(address(1));

        vm.expectRevert(PasswordStore.PasswordStore__NotOwner.selector);
        passwordStore.getPassword();
    }

    // // fuzz test to confirm anyone can set the password.
    // function test_non_owner_sets_password(address nonOwner) public {
    //     vm.prank(nonOwner);
    //     string memory expectedPassword = "myNewPassword";
    //     passwordStore.setPassword(expectedPassword);

    //     vm.prank(owner);
    //     string memory actualPassword = passwordStore.getPassword();

    //     assertEq(actualPassword, expectedPassword);
    // }

    // test to confirm password is visible

    function test_password_is_visible() public {
        // so how do we test this?
        /*
        * so the typical flow is supposed to be this:
        * owner sets password by calling setPassword() -> owner retrieves password through getPassword()
        * but how else can we get this? storage! in the evm we can read from storage. we just need to know the slot the password is set at.
        * test flow:
        owner setspassword -> we read storage to retrieve password -> owner getsPassword -> we compare if our values are the same.
         */

        string memory password = "Hello2012";

        vm.startPrank(owner);
        passwordStore.setPassword(password); // set password

        string memory savedPassword = passwordStore.getPassword(); //retrieve saved password
        vm.stopPrank();
        // now we'll have to see how visible the variable is. we'll read from storage using ``function load(address account, bytes32 slot) external view returns (bytes32 value);``

        bytes32 retrievedPassword = vm.load(address(passwordStore), bytes32(uint256(1))); // reading from storage slot 1 (where s_password is stored) of the contract address.

        // string memory recovered = string(abi.encodePacked(retrievedPassword)); // weird things happen when you attempt a direct typecast with abi.encodePacked

        string memory recovered = parseShortString(retrievedPassword); // convert raw fixed bytes to string.

        assertEq(savedPassword, recovered); // "Hello2012" == "Hello2012"
    }

    function test_anyone_can_set_password() public {
        address user = makeAddr("USER");
        string memory userPassword = "highBurger";
        string memory ownerPassword = "OWNER";

        vm.prank(owner);
        passwordStore.setPassword(ownerPassword);

        vm.prank(user);
        passwordStore.setPassword(userPassword);

        vm.prank(owner);
        string memory realPassword = passwordStore.getPassword();

        assertEq(realPassword, userPassword);
    }

    function parseShortString(bytes32 rawData) internal pure returns (string memory) {
        uint8 strLength = uint8(uint256(rawData) & 0xff) / 2;
        bytes memory recoveredBytes = new bytes(strLength);
        for (uint256 i = 0; i < strLength; i++) {
            recoveredBytes[i] = rawData[i];
        }
        return string(recoveredBytes);
    }
}
