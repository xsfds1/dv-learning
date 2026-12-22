# Digital IC Verification Learning

SystemVerilog/UVM 数字 IC 验证学习项目，使用 VCS、Verdi 进行仿真与调试。

| 项目 | 验证内容 |
| --- | --- |
| [FIFO](fifo-uvm/README.md) | 队列参考模型、空满边界、同时读写、复位、加权随机与交叉覆盖 |
| [APB](apb-uvm/README.md) | 寄存器读写、错误响应、等待与连续传输、协议断言、RAL 与虚拟序列 |
| [轮询仲裁器](arb-uvm/README.md) | 轮询、屏蔽、锁定、停靠与状态参考模型 |
| [双口同步 RAM](ram-uvm/README.md) | 双端口并行激励、共享参考存储器、逐位写使能、跨端口读回与同址并发访问 |

各项目包含 RTL、UVM testbench 和简要说明。

仲裁器和双口 RAM 的 RTL 来自 [trs-bruce/cbb](https://github.com/trs-bruce/cbb)。来源与许可见 [仲裁器说明](arb-uvm/SOURCE.md) 和 [双口 RAM 说明](ram-uvm/SOURCE.md)。
