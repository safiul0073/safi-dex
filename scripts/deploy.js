/** @format */

// scripts/deploy.js
import hardhat from "hardhat";

const { ethers } = hardhat;

async function main() {
    const [deployer] = await ethers.getSigners();
    console.log("Deploying contracts with:", deployer.address);

    // Deploy SAFIToken
    const SAFIToken = await ethers.getContractFactory("SAFIToken");
    const safi = await SAFIToken.deploy(1_000_000); // initial supply
    await safi.deployed();
    console.log("SAFI Token deployed at:", safi.address);

    // Deploy MockUSDT
    const MockUSDT = await ethers.getContractFactory("MockUSDT");
    const usdt = await MockUSDT.deploy();
    await usdt.deployed();
    console.log("Mock USDT deployed at:", usdt.address);

    // Deploy SAFIPresale
    const SAFIPresale = await ethers.getContractFactory("SAFIPresale");
    const presale = await SAFIPresale.deploy(safi.address, usdt.address, deployer.address);
    await presale.deployed();
    console.log("Presale deployed at:", presale.address);
}

main().catch((error) => {
    console.error(error);
    process.exit(1);
});
