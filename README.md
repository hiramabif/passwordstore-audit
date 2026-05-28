# PasswordStore Security Audit (Portfolio Project)

<br/>
<p align="center">
  <img src="./password-store-logo.png" width="380" alt="password-store">
</p>
<br/>

Welcome to the **PasswordStore Security Audit Portfolio**! This repository documents a comprehensive, end-to-end security review of the `PasswordStore` smart contract.

This project was completed as part of the [Cyfrin Updraft Smart Contract Security Course](https://updraft.cyfrin.io/courses/security). It serves as a practical showcase of smart contract auditing, EVM storage analysis, test-driven vulnerability verification (Foundry PoC), and professional report writing.

---

## The Map (Quick Navigation)

This repository is structured to act as an easy-to-navigate map of findings, technical learnings, and proof-of-concepts:

```mermaid
graph TD
    A[README.md - Start Here] --> B[src/PasswordStore.sol - Audited Code]
    A --> C[audit-data/audit-report.md - Security Findings]
    A --> D[audit-data/notes.md - EVM & Auditing Reference Notes]
    A --> E[test/PasswordStore.t.sol - Invariant Tests & PoCs]
```

### 1. [Audit Report (audit-report.md)](audit-data/audit-report.md)

The formal audit report documenting the critical vulnerabilities discovered in `PasswordStore`:

- **`[H-01] s_password is stored onchain and can be accessed by anyone`:** The transparency of public blockchain storage bypassing Solidity `private` modifiers.
- **`[H-02] Lack of Access Controls in setPassword`:** Business logic failure allowing unauthorized actors to overwrite passwords.
- **`[L-01] Initialization Timeframe Vulnerability`:** An uninitialized state security gap.

### 2. [Reference Notes & EVM Learnings (notes.md)](audit-data/notes.md)

A detailed, structured reference notebook covering:

- **EVM Storage Layout:** In-depth explanation of how variables, mappings, dynamic arrays, and short vs. long strings ($\le 31$ bytes vs. $\ge 32$ bytes) are packed in storage.
- **Foundry Cheatcodes:** Quick-reference guide on `vm.load`, `vm.prank`, and `vm.expectRevert`.
- **The Attacker's Mindset:** How to execute reverse-flow threat analysis (Start from Sink $\rightarrow$ Map Invariants $\rightarrow$ Work Backwards).
- **Triage Best Practices:** Distinguishing real exploits from false positives (using the constructor owner-lockout case study).

### 3. [Source Code (PasswordStore.sol)](src/PasswordStore.sol)

The original smart contract reviewed during the audit, including raw inline developer comments and auditor annotations.

### 4. [PoC (PasswordStore.t.sol)](test/PasswordStore.t.sol)

A Foundry-based test suite that mathematically validates the identified vulnerabilities using assertions (`assertEq`).

- Includes tests bypassing Solidity visibility to read storage slots via `vm.load`.
- Includes unauthorized state modification exploits via `vm.prank`.

---

## Resources & Links

- **Course:** [Cyfrin Updraft Smart Contract Security Course](https://github.com/Cyfrin/security-and-auditing-full-course-s23)
- **Original Repository:** [Cyfrin's 3-passwordstore-audit](https://github.com/Cyfrin/3-passwordstore-audit)

---

## Getting Started & Technical Usage

### Requirements

- [Git](https://git-scm.com/) (Confirm with `git --version`)
- [Foundry](https://getfoundry.sh/) (Confirm with `forge --version`)

### Quickstart

1. Clone the repository:
   ```bash
   git clone https://github.com/Cyfrin/3-passwordstore-audit
   cd 3-passwordstore-audit
   ```
2. Build the project:
   ```bash
   forge build
   ```
3. Run the test suite (verifying the PoCs):
   ```bash
   forge test
   ```
4. View code coverage:
   ```bash
   forge coverage
   ```
