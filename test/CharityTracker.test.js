const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("CharityTracker Protocol", function () {
  let tracker;
  let charity, donor1, donor2, newCharity, unauthorized;

  beforeEach(async function () {
    [charity, donor1, donor2, newCharity, unauthorized] = await ethers.getSigners();

    const TrackerFactory = await ethers.getContractFactory("CharityTracker");
    tracker = await TrackerFactory.deploy();
    await tracker.waitForDeployment();
  });

  describe("Initialization & Default State", function () {
    it("should set deployer as the initial charity administrator", async function () {
      expect(await tracker.charityAddress()).to.equal(charity.address);
      expect(await tracker.totalRaised()).to.equal(0);
      expect(await tracker.getDonationCount()).to.equal(0);
    });
  });

  describe("Donation Mechanics", function () {
    it("should accept donations, track balances, and emit DonationReceived", async function () {
      const donationAmount = ethers.parseEther("1.5");

      await expect(
        tracker.connect(donor1).donate({ value: donationAmount })
      )
        .to.emit(tracker, "DonationReceived")
        .withArgs(donor1.address, donationAmount, (await ethers.provider.getBlock("latest")).timestamp + 1, donationAmount);

      expect(await tracker.totalRaised()).to.equal(donationAmount);
      expect(await tracker.totalDonatedBy(donor1.address)).to.equal(donationAmount);
      expect(await tracker.getDonationCount()).to.equal(1);
      expect(await ethers.provider.getBalance(await tracker.getAddress())).to.equal(donationAmount);
    });

    it("should accept direct Ether transfers via receive() fallback", async function () {
      const amount = ethers.parseEther("0.75");
      await donor1.sendTransaction({
        to: await tracker.getAddress(),
        value: amount,
      });

      expect(await tracker.totalRaised()).to.equal(amount);
      expect(await tracker.totalDonatedBy(donor1.address)).to.equal(amount);
      expect(await tracker.getDonationCount()).to.equal(1);
    });

    it("should reject zero-value donations", async function () {
      await expect(
        tracker.connect(donor1).donate({ value: 0 })
      ).to.be.revertedWithCustomError(tracker, "ZeroDonation");
    });

    it("should accurately track donations across multiple donors", async function () {
      await tracker.connect(donor1).donate({ value: ethers.parseEther("1.0") });
      await tracker.connect(donor2).donate({ value: ethers.parseEther("2.0") });
      await tracker.connect(donor1).donate({ value: ethers.parseEther("0.5") });

      expect(await tracker.totalRaised()).to.equal(ethers.parseEther("3.5"));
      expect(await tracker.totalDonatedBy(donor1.address)).to.equal(ethers.parseEther("1.5"));
      expect(await tracker.totalDonatedBy(donor2.address)).to.equal(ethers.parseEther("2.0"));

      const donor1History = await tracker.getDonationsByDonor(donor1.address);
      expect(donor1History.length).to.equal(2);
      expect(donor1History[0].amount).to.equal(ethers.parseEther("1.0"));
      expect(donor1History[1].amount).to.equal(ethers.parseEther("0.5"));
    });
  });

  describe("Disbursement & Access Control", function () {
    beforeEach(async function () {
      await tracker.connect(donor1).donate({ value: ethers.parseEther("5.0") });
    });

    it("should allow charity to withdraw full balance and emit FundsWithdrawn", async function () {
      const contractAddress = await tracker.getAddress();
      const initialCharityBal = await ethers.provider.getBalance(charity.address);

      const tx = await tracker.connect(charity).withdraw();
      const receipt = await tx.wait();
      const gasCost = receipt.gasUsed * receipt.gasPrice;

      expect(await ethers.provider.getBalance(contractAddress)).to.equal(0);
      const finalCharityBal = await ethers.provider.getBalance(charity.address);
      expect(finalCharityBal + gasCost - initialCharityBal).to.equal(ethers.parseEther("5.0"));
    });

    it("should prevent non-charity accounts from withdrawing", async function () {
      await expect(
        tracker.connect(unauthorized).withdraw()
      ).to.be.revertedWithCustomError(tracker, "OnlyCharity");
    });

    it("should reject withdrawal when contract balance is 0", async function () {
      await tracker.connect(charity).withdraw();

      await expect(
        tracker.connect(charity).withdraw()
      ).to.be.revertedWithCustomError(tracker, "ZeroBalance");
    });

    it("should allow partial withdrawals via withdrawAmount", async function () {
      const partialAmount = ethers.parseEther("2.0");
      await tracker.connect(charity).withdrawAmount(partialAmount);

      expect(await ethers.provider.getBalance(await tracker.getAddress())).to.equal(
        ethers.parseEther("3.0")
      );
    });

    it("should reject partial withdrawal exceeding contract balance", async function () {
      await expect(
        tracker.connect(charity).withdrawAmount(ethers.parseEther("10.0"))
      ).to.be.revertedWithCustomError(tracker, "InsufficientContractBalance");
    });
  });

  describe("Administration", function () {
    it("should allow charity to update beneficiary address", async function () {
      await expect(tracker.connect(charity).updateCharityAddress(newCharity.address))
        .to.emit(tracker, "CharityAddressUpdated")
        .withArgs(charity.address, newCharity.address);

      expect(await tracker.charityAddress()).to.equal(newCharity.address);
    });

    it("should reject non-charity updates to charity address", async function () {
      await expect(
        tracker.connect(unauthorized).updateCharityAddress(unauthorized.address)
      ).to.be.revertedWithCustomError(tracker, "OnlyCharity");
    });

    it("should reject updating charity to zero address", async function () {
      await expect(
        tracker.connect(charity).updateCharityAddress(ethers.ZeroAddress)
      ).to.be.revertedWithCustomError(tracker, "InvalidAddress");
    });
  });
});
