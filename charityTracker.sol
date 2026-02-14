// SPDX-License-Identifier: MIT
//24bcc7065
//yakshitha mudukuri
pragma solidity ^0.8.0;

contract CharityTracker {
    address public charityAddress;
    uint256 public totalRaised;
    
    // Struct to hold donation details
    struct Donation {
        address donor;
        uint256 amount;
        uint256 timestamp;
    }
    
    // List to store all donations
    Donation[] public donationHistory;

    // --- AUTOMATIC SETUP ---
    // We removed the argument. Now, whoever deploys this contract 
    // is automatically the "charity" (Admin).
    constructor() {
        charityAddress = msg.sender;
    }

    function donate() public payable {
        require(msg.value > 0, "Donation must be > 0");
        
        totalRaised += msg.value;
        
        // Record the donation
        donationHistory.push(Donation(msg.sender, msg.value, block.timestamp));
    }

    function withdraw() public {
        require(msg.sender == charityAddress, "Only charity can withdraw");
        
        // --- FIXED WARNING ---
        // Using 'call' instead of 'transfer' prevents the yellow warning
        (bool success, ) = payable(charityAddress).call{value: address(this).balance}("");
        require(success, "Withdrawal failed");
    }

    function getDonations() public view returns (Donation[] memory) {
        return donationHistory;
    }
}