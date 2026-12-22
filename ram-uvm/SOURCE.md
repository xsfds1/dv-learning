# RTL 来源

- 上游项目为 [trs-bruce/cbb](https://github.com/trs-bruce/cbb)。
- [双口 RAM RTL](https://github.com/trs-bruce/cbb/blob/main/mem/cbb_ram_dp/cbb_ram_dp.v) 对应本目录的 [ram_dp/cbb_ram_dp.v](ram_dp/cbb_ram_dp.v)，模块名为 `CBB_RAM_DP`。
- 验证规格参考 [CBB_RAM_DP 用户指南](https://github.com/trs-bruce/cbb/blob/main/mem/cbb_ram_dp/cbb_ram_dp_ug.md)。
- 原文件保留 Copyright 2026 TeraSilicon, Inc.（特瑞思）及 Apache-2.0 标识，许可全文见 [LICENSE](LICENSE)。

本项目的验证代码包括 [仿真顶层](tb_uvm_ram_dp.sv)、[接口与断言](ram_dp/ram_if.sv) 和 `ram_dp/` 下的 UVM 类。测试采用默认 8 位地址、32 位数据的行为模型，两个端口接同一个时钟。同拍同址访问结果仅针对该模型和配置。
