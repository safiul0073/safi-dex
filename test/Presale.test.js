const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("SAFI Presale", function () {
  let owner, user1, user2;
  let SAFI, safiToken;
  let USDT, usdtToken;
  let Presale, presale;

  beforeEach(async function () {
    [owner, user1, user2] = await ethers.getSigners();

    // Deploy mock USDT
    USDT = await ethers.getContractFactory("ERC20Mock");
    usdtToken = await USDT.deploy("Tether USD", "USDT", ethers.utils.parseUnits("1000000", 6));
    await usdtToken.deployed();

    // Deploy SAFI Token
    SAFI = await ethers.getContractFactory("SAFI");
    safiToken = await SAFI.deploy(ethers.utils.parseUnits("50000000", 18)); // 50M SAFI
    await safiToken.deployed();

    // Deploy Presale
    Presale = await ethers.getContractFactory("Presale");
    presale = await Presale.deploy(safiToken.address, usdtToken.address);
    await presale.deployed();

    // Transfer SAFI tokens to presale contract
    await safiToken.transfer(presale.address, ethers.utils.parseUnits("40000000", 18));
  });

  it("Should deploy correctly", async function () {
    expect(await safiToken.totalSupply()).to.equal(ethers.utils.parseUnits("50000000", 18));
    expect(await presale.owner()).to.equal(owner.address);
  });

  it("Should allow buying in Seed Round", async function () {
    // user1 gets some USDT
    await usdtToken.transfer(user1.address, ethers.utils.parseUnits("1000", 6));

    // user1 approves Presale
    await usdtToken.connect(user1).approve(presale.address, ethers.utils.parseUnits("1000", 6));

    // buy SAFI (Seed round price = $0.025)
    await presale.connect(user1).buyTokens(ethers.utils.parseUnits("100", 6)); // 100 USDT

    const balance = await safiToken.balanceOf(user1.address);
    // SAFI = 100 / 0.025 = 4000
    expect(balance).to.equal(ethers.utils.parseUnits("4000", 18));
  });

  it("Should move to Private Round and apply new price", async function () {
    await presale.setStage(1); // Private Round

    await usdtToken.transfer(user1.address, ethers.utils.parseUnits("320", 6));
    await usdtToken.connect(user1).approve(presale.address, ethers.utils.parseUnits("320", 6));

    await presale.connect(user1).buyTokens(ethers.utils.parseUnits("320", 6));

    const balance = await safiToken.balanceOf(user1.address);
    // SAFI = 320 / 0.032 = 10000
    expect(balance).to.equal(ethers.utils.parseUnits("10000", 18));
  });

  it("Should enforce round caps", async function () {
    await presale.setStage(0); // Seed Round
    await usdtToken.transfer(user1.address, ethers.utils.parseUnits("500000", 6));
    await usdtToken.connect(user1).approve(presale.address, ethers.utils.parseUnits("500000", 6));

    // Try exceeding cap (Seed cap = 10M SAFI = 250k USDT)
    await expect(
      presale.connect(user1).buyTokens(ethers.utils.parseUnits("300000", 6))
    ).to.be.revertedWith("Exceeds round cap");
  });

  it("Only owner can set stage", async function () {
    await expect(presale.connect(user1).setStage(2)).to.be.revertedWith("Ownable: caller is not the owner");
  });
});
