# PasswordStore Audit Reference Notes & Deep Dive

These notes serve as a comprehensive reference guide documenting the key learnings, EVM architecture insights, and security methodologies discovered during the `PasswordStore` audit.

---

## Audit Summary & Key Findings

During this audit, several vulnerabilities ranging from critical/high-severity business logic errors to minor documentation omissions were uncovered:

### [H-01] Transparency of EVM Storage (`s_password` is Public)

- **Location:** [`PasswordStore.sol` lines 13-15](file:///Users/meta.mansa/swe/sol/security/3-passwordstore-audit/src/PasswordStore.sol#L13-L15)
- **Core Vulnerability:** The contract declares `s_password` with `private` visibility under the assumption that it keeps the data secret. However, **all data on a public blockchain is fully transparent and readable**. The `private` visibility modifier only restricts other smart contracts from reading the variable directly via Solidity; it does not encrypt or hide it from off-chain observers who can query the storage slots directly.
- **Key Learning:** Never store sensitive, unencrypted data (e.g., passwords, API keys, private credentials) on-chain.

> [!NOTE]
> **Code Comments & PoC Insights on Storage Reading:**
>
> - **Standard Flow vs. Storage Bypass:**
>   - _The Standard Flow:_ The owner sets the password via `setPassword()`, and retrieves it via `getPassword()`. Any other user calling `getPassword()` gets reverted by the contract's access controls.
>   - _The Storage Bypass:_ Since the EVM allows raw storage slot reads, we can completely bypass the smart contract's execution logic and access controls. Rather than calling a function, an attacker/observer loads the storage slot corresponding to the variable directly.
> - **Reading the Storage Slot:**
>   - Since `s_owner` is at slot `0` and `s_password` is at slot `1`, the password can be retrieved directly from slot `1` at the contract address.
>   - As noted in the PoC: _"now we'll have to see how visible the variable is. we'll read from storage using `function load(address account, bytes32 slot) external view returns (bytes32 value);`"_
>   - This proves that Solidity's `private` visibility does not hide any state variables from external observation.

### [H-02] Lack of Access Controls in `setPassword`

- **Location:** [`PasswordStore.sol` lines 29-32](file:///Users/meta.mansa/swe/sol/security/3-passwordstore-audit/src/PasswordStore.sol#L29-L32)
- **Core Vulnerability:** The `setPassword` function lacks access control checks, allowing **any caller** to overwrite the stored password, violating the core protocol rule that only the owner should be allowed to set passwords.
- **Key Learning:** Always validate access controls on administrative or state-modifying functions that should be restricted to privileged roles.

### [L-01] Initialization Timeframe Vulnerability

- **Location:** [`PasswordStore.sol` Constructor](file:///Users/meta.mansa/swe/sol/security/3-passwordstore-audit/src/PasswordStore.sol#L19-L22)
- **Core Vulnerability:** The contract does not initialize the password during deployment. Consequently, the password remains in its default state (an empty string `""`) until the owner explicitly sets it, creating a timeline where the system state is uninitialized.
- **Key Learning:** Initialize critical variables in the constructor to avoid uninitialized states.

---

## 2. EVM Storage & Smart Contract Layout Deep Dive

To understand how `[H-01]` works and how an auditor/attacker can read the password, we must understand how the **Ethereum Virtual Machine (EVM)** structures contract storage.

### The 32-Byte Slot Model

- Contract storage is a key-value store of `uint256` keys to `uint256` values (both are 32 bytes / 256 bits).
- Storage is initialized to `0` for all slots.
- State variables are laid out **sequentially** starting from slot `0` in the order they are declared in the contract.

### Variable Packing Rules

Solidity optimizes gas by packing multiple state variables into a single 32-byte slot if they fit.

1. The first variable is placed at the lower-order (rightmost) bytes of the slot.
2. If subsequent variables fit into the remaining bytes of the same 32-byte slot, they are packed together.
3. If a variable does not fit, it is moved to the next slot.
4. **Inheritance:** State variables of base contracts occupy slots first, followed by derived contracts.

> [!NOTE]
> `constant` and `immutable` variables do not occupy storage slots!
>
> - **Constants:** Evaluated at compile-time and replaced directly in the instruction stream.
> - **Immutables:** Evaluated at deploy-time and injected directly into the runtime bytecode.

### Advanced Data Structures in Storage

#### 1. Mappings

Mappings do not store values sequentially because they can contain arbitrary keys. Instead:

- The mapping slot itself (e.g., slot `p`) remains empty and acts as a marker.
- The value for a key `k` is stored at a slot calculated using a Keccak-256 hash:
  $$\text{Slot} = \text{keccak256}(\text{abi.encode}(k, p))$$
- **Nested Mappings:** For `mapping(key1 => mapping(key2 => Value)) s_map` at slot `p`:
  $$\text{Slot} = \text{keccak256}(\text{abi.encode}(key2, \text{keccak256}(\text{abi.encode}(key1, p))))$$

#### 2. Dynamic Arrays

For a dynamic array `T[] s_arr` declared at slot `p`:

- Slot `p` stores the **length** of the array.
- The actual elements are stored sequentially starting at:
  $$\text{Start Slot} = \text{keccak256}(\text{abi.encode}(p))$$
- The element at index `i` is located at:
  $$\text{Slot} = \text{keccak256}(\text{abi.encode}(p)) + i$$

#### 3. Strings and Bytes (Dynamic Size Types)

Solidity handles `string` and `bytes` with a clever gas-optimization trick depending on the length of the data:

| Type             | Data Length    | Slot `p` Contents                                                              | Data Storage Location                                                 |
| :--------------- | :------------- | :----------------------------------------------------------------------------- | :-------------------------------------------------------------------- |
| **Short String** | $\le 31$ bytes | Left-aligned string characters + Lowest byte stores $(\text{length} \times 2)$ | In slot `p` directly                                                  |
| **Long String**  | $\ge 32$ bytes | Stores $(\text{length} \times 2 + 1)$                                          | Sequential slots starting at $\text{keccak256}(\text{abi.encode}(p))$ |

> [!TIP]
> **Why length $\times 2$?**
> The lowest bit of the storage slot serves as a flag:
>
> - `0` means **Short String** (length is even when multiplied by 2).
> - `1` means **Long String** (length is odd when multiplied by 2 and incremented by 1).
>   This allows the EVM to instantly determine how to parse the string with a single bitwise check.

### Constructor & Functions Layout

- **Do functions occupy storage slots?** No. Functions represent executable code. They are compiled into EVM bytecode and stored in the **Code Space** of the contract, not the state storage.
- **Does the constructor occupy storage slots?** No. The constructor code is part of the **Creation Bytecode**. It runs once during contract deployment to initialize storage slots (e.g., setting `s_owner = msg.sender`), and then is discarded. It is never included in the deployed **Runtime Bytecode** or stored in contract storage.

---

## 3. Foundry Cheatcodes Cheat Sheet

Foundry's `forge` framework uses **Cheatcodes** (exposed via `vm`) to manipulate the state of the local EVM, allowing auditors to test invariants and bypass network/language constraints.

### Core Cheatcodes Used in this Audit

#### `vm.load(address account, bytes32 slot) -> bytes32`

- **Purpose:** Bypasses Solidity visibility modifiers (`private`/`internal`) to read the exact 32 bytes stored at any specific storage slot of a contract.
- **Usage in `PasswordStore`:**
  ```solidity
  bytes32 retrievedPassword = vm.load(address(passwordStore), bytes32(uint256(1)));
  ```
  Since `s_owner` is at slot `0` and `s_password` is at slot `1`, this reads the password directly from slot `1`.

#### `vm.prank(address sender)` / `vm.startPrank(address sender)`

- **Purpose:** Sets the `msg.sender` for the next call (`vm.prank`) or for all subsequent calls until `vm.stopPrank()` is called.
- **Usage in `PasswordStore`:**
  ```solidity
  vm.prank(user);
  passwordStore.setPassword(userPassword);
  ```
  This mimics an arbitrary external actor calling the contract to prove that access controls are missing.

#### `vm.expectRevert(bytes selector)`

- **Purpose:** Asserts that the very next external call will revert with a specific error signature.
- **Usage in `PasswordStore`:**
  ```solidity
  vm.expectRevert(PasswordStore.PasswordStore__NotOwner.selector);
  passwordStore.getPassword();
  ```

---

## 4. The Attacker's Mindset & Auditing Methodology

A successful audit requires thinking like an adversary who wants to extract value or disrupt the system. Rather than reading the code line-by-line aimlessly, follow this systematic **Reverse-Flow Audit Protocol**:

```mermaid
graph TD
    A[1. Identify the Sink] --> B[2. Identify Core Invariants]
    B --> C[3. Map Input Vectors & Entrypoints]
    C --> D[4. Work Backwards to Manipulate State]
    D --> E[5. Construct Mathematical PoC]
```

### Step 1: Start from the Sink (Data/Value Exits)

Always look at where value or sensitive data leaves the system.

- **Ask:** Where can token transfers occur? Where is ether sent? Where does critical state get queried or modified?
- **In `PasswordStore`:**
  - **The Data Sink:** `getPassword()` returns the password to the caller.
  - **The State Sink:** `setPassword(string)` updates the contract's storage.

### Step 2: Identify Core Invariants

Identify the absolute rules that the protocol claims must **always** hold true under any circumstances.

- **Stated Invariant 1:** Only the owner can view the password.
- **Stated Invariant 2:** Only the owner can update the password.
- **Implicit Invariant 3:** The password should remain secret from the public.

### Step 3: Map Input Vectors & Entrypoints

Examine all public and external entrypoints that accept user inputs or state transitions.

- **Functions:** `setPassword(string)`, `getPassword()`.
- **Roles:** `owner` vs. anyone else.

### Step 4: Work Backwards to Manipulate Invariants

Now, construct paths to break those invariants using the entrypoints, looking for mismatches between the code implementation and the invariants.

- **Targeting Invariant 2 (Only owner can update):**
  - _Code Check:_ Does `setPassword` check if `msg.sender == s_owner`?
  - _Discovery:_ No! The function lacks any check.
  - _Attack Vector:_ Any user can call `setPassword(newPassword)` to overwrite the owner's password.

- **Targeting Invariant 3 (Password must be secret):**
  - _Code Check:_ How is `s_password` stored? It is marked `private`.
  - _EVM Reality:_ The blockchain is public. Storage is fully queryable.
  - _Attack Vector:_ Anyone can compute the storage slot (`slot 1`) and query it via RPC or Foundry `vm.load()`.

### Step 5: Construct Empirical Proofs (PoC)

To confirm the vulnerability is valid, write a Foundry unit test using cheatcodes that proves the breakdown of the invariant with exact state verification using `assertEq`.

```solidity
function test_password_is_visible() public {
    string memory password = "Hello2012";

    vm.prank(owner);
    passwordStore.setPassword(password);

    // Read the contract storage slot directly bypassing visibility modifier
    bytes32 retrievedPassword = vm.load(address(passwordStore), bytes32(uint256(1)));
    string memory recovered = parseShortString(retrievedPassword);

    // Mathematical proof of invariant failure
    assertEq(recovered, password);
}
```

**Note**: It is my personal preference to use `assertEq()` because it forces a strict exact state match between what the attack result and the poc result.
