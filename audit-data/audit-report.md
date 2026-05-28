### [H-01] s_password is stored onchain and can be accessible to anyone

**Description:**
The password is stored in the `s_password` variable within the contract. This makes it accessible to anyone. Despite all data being stored on the blockchain, despite their visibility tag, can be read by anyone. The visibility tag (public,private,external,internal) only affects interactions with such variables or functions by contracts and scripts. It does not automatically hide a variable.

`s_password` being stored onChain completely breaks the core invariant that the password should be secret.

**Impact:**
`s_password` being stored onChain completely breaks the core invariant that the password should be secret. Anyone can know the password.

**Proof of Concept:**

    ```diff

        +  function parseShortString(bytes32 rawData) internal pure returns (string memory) {
            uint8 strLength = uint8(uint256(rawData) & 0xff) / 2;
            bytes memory recoveredBytes = new bytes(strLength);
            for (uint256 i = 0; i < strLength; i++) {
                recoveredBytes[i] = rawData[i];
            }
            return string(recoveredBytes);
        }
    ```

    ```solidity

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
    ```

**Recommended Mitigation:**

Store password off chain.

```diff
-  string private s_password;
```

### [H-02] Lack of Access Controls in `PasswordStore::setPassword()` means anyone can set the password

**Description:**
`setPassword()` lacks the necessary access control and owner checks. This means anyone can call the function and set the password.

**Impact:**
High: It leaves the function exposed to external calls from anyone.

**Proof of Concept:**

    ```solidity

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
        ```

**Recommended Mitigation:**

```diff
  function setPassword(string memory newPassword) external {
    +     if (msg.sender != s_owner) {
            revert PasswordStore__NotOwner();
        }
        s_password = newPassword;
        emit SetNetPassword();
    }

```

### [L-01] Initialization Timeframe Vulnerability

**Description:**
The PasswordStore contract exhibits an initialization timeframe vulnerability. This means that there is a period between contract deployment and the explicit call to setPassword during which the password remains in its default state. The contract does not set the password during its construction (in the constructor). As a result, when the contract is initially deployed, the password remains uninitialized, taking on the default value for a string, which is an empty string.

During this initialization timeframe, the contract's password is effectively empty and can be considered a security gap.

**Impact:**
The impact of this vulnerability is that during the initialization timeframe, the contract's password is left empty, potentially exposing the contract to unauthorized access or unintended behavior.

**Proof of Concept:**

**Recommended Mitigation:**
To mitigate the initialization timeframe vulnerability, consider setting a password value during the contract's deployment (in the constructor). This initial value can be passed in the constructor parameters.

### [L-01] Title (ROOT CAUSE + IMPACT)

**Description:**

**Impact:**

**Proof of Concept:**

**Recommended Mitigation:**
