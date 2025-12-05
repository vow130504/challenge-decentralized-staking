// SPDX-License-Identifier: MIT
pragma solidity 0.8.20;

import "hardhat/console.sol";
import "./ExampleExternalContract.sol";

contract Staker {
    ExampleExternalContract public exampleExternalContract;

    // Mapping theo dõi số dư của từng người dùng
    mapping(address => uint256) public balances;

    // Ngưỡng mục tiêu: 1 ether
    uint256 public constant threshold = 1 ether;

    // Sự kiện Stake để frontend hiển thị
    event Stake(address indexed sender, uint256 amount);

    // Deadline: 30 giây để test (có thể chỉnh lại 72 hours khi chạy thật)
    uint256 public deadline = block.timestamp + 30 seconds;

    // Biến trạng thái để cho phép rút tiền nếu không đạt ngưỡng
    bool public openForWithdraw = false;

    // Modifier: Chặn các hành động nếu External Contract đã hoàn thành
    modifier notCompleted() {
        bool completed = exampleExternalContract.completed();
        require(!completed, "ExampleExternalContract is already completed!");
        _;
    }

    constructor(address exampleExternalContractAddress) {
        exampleExternalContract = ExampleExternalContract(exampleExternalContractAddress);
    }

    // --- CẬP NHẬT QUAN TRỌNG CHO CHECKPOINT 3 ---
    // Thêm modifier 'notCompleted' vào đây để tránh kẹt tiền sau khi đã execute thành công
    function stake() public payable notCompleted {
        // (Tùy chọn) Chặn stake sau deadline nếu muốn
        // require(block.timestamp < deadline, "Deadline has passed");

        balances[msg.sender] += msg.value;
        emit Stake(msg.sender, msg.value);
    }

    // Hàm execute: Gọi sau khi deadline đã qua
    function execute() public notCompleted {
        require(block.timestamp >= deadline, "Deadline has not passed yet");

        if (address(this).balance >= threshold) {
            // Thành công: Gửi tiền đi
            exampleExternalContract.complete{ value: address(this).balance }();
        } else {
            // Thất bại: Mở rút tiền
            openForWithdraw = true;
        }
    }

    // Hàm withdraw: Rút tiền về nếu thất bại
    function withdraw() public notCompleted {
        require(openForWithdraw, "Not open for withdraw");

        uint256 userBalance = balances[msg.sender];
        require(userBalance > 0, "You have no balance to withdraw");

        balances[msg.sender] = 0;

        (bool sent, ) = msg.sender.call{ value: userBalance }("");
        require(sent, "Failed to send Ether");
    }

    // Hàm timeLeft
    function timeLeft() public view returns (uint256) {
        if (block.timestamp >= deadline) {
            return 0;
        }
        return deadline - block.timestamp;
    }

    // Hàm receive: Tự động gọi stake() khi nhận ETH
    // Đây là yêu cầu UX của Checkpoint 3
    receive() external payable {
        stake();
    }
}
