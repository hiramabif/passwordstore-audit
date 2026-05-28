// SPDX-License-Identifier: MIT
pragma solidity >= 0.8.18;
/*
 * @author not-so-secure-dev
 * @title PasswordStore
 * @notice This contract allows you to store a private password that others won't be able to see. 
 * You can update your password at any time.
 */

contract PasswordStore {
    error PasswordStore__NotOwner();

    address private s_owner; // storage slot: 0
    // @audit the ``s_password`` is not private. all data onchain is public.
    string private s_password; // storage slot: 1

    event SetNetPassword();

    constructor() {
        // ! there's a bug here. this sets it to the deployer address and there is no way to reset. this may mean a locked owner and a one-time password set. a: no bug. false positive. the intention is for a single user of this smart contract who is also the owner/deployer eoa.
        s_owner = msg.sender;
    }

    /*
     * @notice This function allows only the owner to set a new password.
     * @param newPassword The new password to set.
     */
    // ! issue there are not access controls in place to enforce onlyOwner setting password. anyone can set a password. ``missing access control``
    function setPassword(string memory newPassword) external {
        s_password = newPassword;
        emit SetNetPassword();
    }

    /*
     * @notice This allows only the owner to retrieve the password.
     * @param newPassword The new password to set.
     * ! missing param, most likely a natspec error.
     */
    function getPassword() external view returns (string memory) {
        if (msg.sender != s_owner) {
            revert PasswordStore__NotOwner();
        }
        return s_password;
    }
}
