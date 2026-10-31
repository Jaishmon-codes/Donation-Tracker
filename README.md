# DonationTracker Protocol

An auditable, transparent smart contract protocol on Ethereum enabling real-time philanthropic tracking, multi-donor accounting, and secure fund disbursements.

---

## 1. Overview

Traditional charitable donation systems lack financial transparency, allowing intermediary overhead and opaque allocation of public contributions. **DonationTracker Protocol** delivers on-chain transparency:

- **Immutable Donation Ledger:** Every incoming contribution records donor address, value in Wei, and block timestamp.
- **Direct & Call Fallbacks:** Supports both direct contract invocations (`donate()`) and automated transfers via `receive()` fallback.
- **Donor-Specific Analytics:** Internal mapping architecture (`mapping(address => uint256)`) tracks aggregate contributions per donor.
- **Protected Disbursements:** Built-in reentrancy guards and zero-balance revert checks prevent drain attacks on withdrawals.
- **Event Streaming:** Emits `DonationReceived`, `FundsWithdrawn`, and `CharityAddressUpdated` events for indexers and dashboards.

---

## 2. Architecture & Transaction Flow

```
   [ Donor Wallet ]
          │
          ├──► donate{value: ETH}() ──┐
          │                           ▼
   [ Direct Transfer ] ──────► receive() ──► [ CharityTracker.sol ]
                                                   │
                                     ┌─────────────┴─────────────┐
                                     ▼                           ▼
                           Record Donation in        Update totalRaised &
                           donationHistory[]         donor specific balance
                                     │
                                     ▼
                           Emit DonationReceived event

   [ Charity Admin ]
          │
          └──► withdraw() ─────────► Verifies onlyCharity + nonReentrant
                                     Disburses available ETH balance
                                     Emits FundsWithdrawn event
```

---

## 3. Contract Interface

### Key Methods
- `donate()`: Payable method to contribute Ether. Reverts if `msg.value == 0`.
- `receive()`: Payable fallback automatically forwarding funds to `donate()`.
- `withdraw()`: Transfers entire contract balance to authorized charity address.
- `withdrawAmount(uint256 _amount)`: Disburses partial funds for operational milestones.
- `updateCharityAddress(address _newCharity)`: Transfers charity administration to a new verified address.
- `getDonations()`: Returns complete donation history array.
- `getDonationsByDonor(address _donor)`: Returns all donations contributed by a specific address.
- `getDonationCount()`: Returns total number of donations processed.

---

## 4. Getting Started

### Prerequisites
- Node.js 20+ LTS
- npm

### Installation
```bash
git clone https://github.com/Jaishmon-codes/Donation-Tracker.git
cd Donation-Tracker
npm install
```

### Compile
```bash
npx hardhat compile
```

### Run Tests
```bash
npx hardhat test
```

---

## 5. Security & Verification

- **Reentrancy Protection:** Mutex-based guard (`nonReentrant`) protects all withdrawal paths.
- **Access Control:** Privileged administrative actions require `onlyCharity` with custom error revert (`OnlyCharity()`).
- **Input Sanitization:** Rejects zero-value donations and transfers to the null address (`InvalidAddress()`).
- **CI Automation:** GitHub Actions workflow verifies compilation and executes the 13-test suite on every commit.

---

## 6. License
MIT License. Created by [Jaishmon M](https://github.com/Jaishmon-codes).
