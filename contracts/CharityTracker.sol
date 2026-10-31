// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title CharityTracker
 * @notice Transparent, auditable donation tracking smart contract on Ethereum
 *         enabling verifiable philanthropic contributions and protected disbursements.
 * @author Jaishmon M
 */
contract CharityTracker {
    // --- Custom Errors ---
    error OnlyCharity();
    error ZeroDonation();
    error ZeroBalance();
    error InsufficientContractBalance(uint256 requested, uint256 available);
    error TransferFailed();
    error InvalidAddress();
    error ReentrancyGuardTriggered();

    // --- State Variables ---
    address public charityAddress;
    uint256 public totalRaised;
    uint256 public totalDonationCount;

    struct Donation {
        address donor;
        uint256 amount;
        uint256 timestamp;
    }

    Donation[] public donationHistory;
    mapping(address => uint256) public totalDonatedBy;
    mapping(address => uint256[]) private donorDonationIndices;

    // --- Mutex Guard ---
    uint256 private _status;
    uint256 private constant _NOT_ENTERED = 1;
    uint256 private constant _ENTERED = 2;

    // --- Events ---
    event DonationReceived(
        address indexed donor,
        uint256 amount,
        uint256 timestamp,
        uint256 newTotalRaised
    );
    event FundsWithdrawn(
        address indexed charity,
        uint256 amount,
        uint256 timestamp
    );
    event CharityAddressUpdated(
        address indexed previousCharity,
        address indexed newCharity
    );

    // --- Modifiers ---
    modifier onlyCharity() {
        if (msg.sender != charityAddress) revert OnlyCharity();
        _;
    }

    modifier nonReentrant() {
        if (_status == _ENTERED) revert ReentrancyGuardTriggered();
        _status = _ENTERED;
        _;
        _status = _NOT_ENTERED;
    }

    constructor() {
        charityAddress = msg.sender;
        _status = _NOT_ENTERED;
    }

    /**
     * @notice Allows donors to send native Ether with recorded donor attribution.
     */
    function donate() public payable {
        if (msg.value == 0) revert ZeroDonation();

        totalRaised += msg.value;
        totalDonatedBy[msg.sender] += msg.value;

        uint256 newIndex = donationHistory.length;
        donationHistory.push(Donation({
            donor: msg.sender,
            amount: msg.value,
            timestamp: block.timestamp
        }));

        donorDonationIndices[msg.sender].push(newIndex);
        totalDonationCount++;

        emit DonationReceived(msg.sender, msg.value, block.timestamp, totalRaised);
    }

    /**
     * @notice Fallback to accept direct Ether transfers and route through donation tracking.
     */
    receive() external payable {
        donate();
    }

    /**
     * @notice Withdraws entire available contract balance to the authorized charity address.
     */
    function withdraw() public onlyCharity nonReentrant {
        uint256 balance = address(this).balance;
        if (balance == 0) revert ZeroBalance();

        emit FundsWithdrawn(charityAddress, balance, block.timestamp);

        (bool success, ) = payable(charityAddress).call{value: balance}("");
        if (!success) revert TransferFailed();
    }

    /**
     * @notice Withdraws a specific partial amount of available funds.
     * @param _amount Amount of Wei to disburse
     */
    function withdrawAmount(uint256 _amount) public onlyCharity nonReentrant {
        if (_amount == 0) revert ZeroDonation();
        uint256 balance = address(this).balance;
        if (_amount > balance) revert InsufficientContractBalance(_amount, balance);

        emit FundsWithdrawn(charityAddress, _amount, block.timestamp);

        (bool success, ) = payable(charityAddress).call{value: _amount}("");
        if (!success) revert TransferFailed();
    }

    /**
     * @notice Updates the charity administrator address.
     * @param _newCharity New beneficiary and administration address
     */
    function updateCharityAddress(address _newCharity) external onlyCharity {
        if (_newCharity == address(0)) revert InvalidAddress();
        address previous = charityAddress;
        charityAddress = _newCharity;
        emit CharityAddressUpdated(previous, _newCharity);
    }

    /**
     * @notice Returns complete array of all donations (backwards-compatible).
     */
    function getDonations() public view returns (Donation[] memory) {
        return donationHistory;
    }

    /**
     * @notice Returns total count of all recorded donations.
     */
    function getDonationCount() external view returns (uint256) {
        return donationHistory.length;
    }

    /**
     * @notice Returns all donation records contributed by a specific donor.
     */
    function getDonationsByDonor(address _donor) external view returns (Donation[] memory) {
        uint256[] memory indices = donorDonationIndices[_donor];
        Donation[] memory donorList = new Donation[](indices.length);
        for (uint256 i = 0; i < indices.length; i++) {
            donorList[i] = donationHistory[indices[i]];
        }
        return donorList;
    }
}
