// SPDX-License-Identifier: MIT
pragma solidity ^0.8.28;

import "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";
import "@openzeppelin/contracts/access/Ownable.sol";
import "@openzeppelin/contracts/utils/ReentrancyGuard.sol";
import "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";


contract SAFIPresale is Ownable, ReentrancyGuard {
    using SafeERC20 for IERC20;

    constructor(
        address safiToken_,
        address usdtToken_,
        address fundReceiver_
    ) Ownable(msg.sender) {
        require(safiToken_ != address(0) && usdtToken_ != address(0) && fundReceiver_ != address(0), "Zero address");
        safi = IERC20(safiToken_);
        usdt = IERC20(usdtToken_);
        fundReceiver = fundReceiver_;
        minTokenToBuy = 1e18; // default minimum
    }
    struct PresaleStage {
        uint256 price;           // price per SAFI (18 decimals)
        uint256 nextStagePrice;  // next stage price (UI)
        uint256 totalUSDValue;   // allocation in USD
        uint256 hardcapUSDT;     // stage hardcap (6 decimals)
        uint256 raisedUSDT;      // raised so far
        bool paused;
        bool exists;
    }

    IERC20 public immutable usdt;
    IERC20 public immutable safi;
    address public fundReceiver;
    uint256 public minTokenToBuy;
    uint256 public currentStageId;
    uint256 public totalStages;

    mapping(uint256 => PresaleStage) public presales;

    /// Events
    event TokensBought(
        uint256 presaleId,
        address indexed user,
        uint256 timestamp,
        bool processed,
        address purchaseToken,
        uint256 tokensBought,
        uint256 amountPaid
    );
    event StageCreated(uint256 indexed stageId, uint256 price, uint256 nextStagePrice, uint256 totalUSDValue, uint256 hardcapUSDT);
    event StageUpdated(uint256 indexed stageId, uint256 price, uint256 nextStagePrice, uint256 totalUSDValue, uint256 hardcapUSDT);
    event StagePaused(uint256 indexed stageId, bool paused);
    event StageSwitched(uint256 indexed stageId);
    event FundReceiverChanged(address indexed newReceiver);
    event MinTokenToBuyChanged(uint256 newMin);

    // --------- Views ---------
    function saleToken() external view returns (address) {
        return address(safi);
    }

    function usdtInterface() external view returns (address) {
        return address(usdt);
    }

    function usdToTokens(uint256 stageId, uint256 usdtAmount) public view returns (uint256) {
        PresaleStage memory st = presales[stageId];
        require(st.exists && st.price > 0, "Stage invalid");
        return (usdtAmount * 1e12 * 1e18) / st.price; // USDT 6 decimals -> SAFI 18 decimals
    }

    // --------- Admin: Stage management ---------
    function createPresale(uint256 price, uint256 nextStagePrice, uint256 totalUSDValue, uint256 usdtHardcap) external onlyOwner {
        require(price > 0 && usdtHardcap > 0, "Invalid inputs");
        uint256 id = ++totalStages;
        presales[id] = PresaleStage({
            price: price,
            nextStagePrice: nextStagePrice,
            totalUSDValue: totalUSDValue,
            hardcapUSDT: usdtHardcap,
            raisedUSDT: 0,
            paused: false,
            exists: true
        });
        if (currentStageId == 0) {
            currentStageId = id;
            emit StageSwitched(id);
        }
        emit StageCreated(id, price, nextStagePrice, totalUSDValue, usdtHardcap);
    }

    function updatePresale(uint256 stageId, uint256 price, uint256 nextStagePrice, uint256 totalUSDValue, uint256 usdtHardcap) external onlyOwner {
        PresaleStage storage st = presales[stageId];
        require(st.exists, "Stage not found");
        st.price = price;
        st.nextStagePrice = nextStagePrice;
        st.totalUSDValue = totalUSDValue;
        st.hardcapUSDT = usdtHardcap;
        emit StageUpdated(stageId, price, nextStagePrice, totalUSDValue, usdtHardcap);
    }

    function setPresaleStage(uint256 stageId) external onlyOwner {
        require(presales[stageId].exists, "Stage not found");
        currentStageId = stageId;
        emit StageSwitched(stageId);
    }

    function pausePresale(uint256 stageId) external onlyOwner {
        PresaleStage storage st = presales[stageId];
        require(st.exists, "Stage not found");
        st.paused = true;
        emit StagePaused(stageId, true);
    }

    function unpausePresale(uint256 stageId) external onlyOwner {
        PresaleStage storage st = presales[stageId];
        require(st.exists, "Stage not found");
        st.paused = false;
        emit StagePaused(stageId, false);
    }

    // --------- Admin: Settings ---------
    function changeFundWallet(address newWallet) external onlyOwner {
        require(newWallet != address(0), "Zero addr");
        fundReceiver = newWallet;
        emit FundReceiverChanged(newWallet);
    }

    function changeMinTokenToBuy(uint256 newMin) external onlyOwner {
        require(newMin > 0, "Min=0");
        minTokenToBuy = newMin;
        emit MinTokenToBuyChanged(newMin);
    }

    // --------- Buy flow ---------
    function buyWithUSDT(uint256 usdtAmount) external nonReentrant {
        PresaleStage storage st = presales[currentStageId];
        require(st.exists && !st.paused, "Stage invalid/paused");
        require(usdtAmount > 0, "Zero amount");
        require(st.raisedUSDT + usdtAmount <= st.hardcapUSDT, "Hardcap reached");

        uint256 tokensToBuy = usdToTokens(currentStageId, usdtAmount);
        require(tokensToBuy >= minTokenToBuy, "Below min");

        usdt.safeTransferFrom(msg.sender, fundReceiver, usdtAmount);
        safi.safeTransfer(msg.sender, tokensToBuy);

        st.raisedUSDT += usdtAmount;

        emit TokensBought(currentStageId, msg.sender, block.timestamp, false, address(usdt), tokensToBuy, usdtAmount);
    }

    // --------- Rescue / Admin ---------
    function withdrawSAFI(uint256 amount, address to) external onlyOwner {
        safi.safeTransfer(to, amount);
    }

    function rescueERC20(address token, uint256 amount, address to) external onlyOwner {
        require(token != address(usdt), "Cannot rescue USDT");
        IERC20(token).safeTransfer(to, amount);
    }
}
