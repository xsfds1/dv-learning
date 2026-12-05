# RTL 来源

- 项目：[trs-bruce/cbb](https://github.com/trs-bruce/cbb)
- 上游文件：[arb/cbb_arb_rr/cbb_arb_rr.v](https://github.com/trs-bruce/cbb/blob/main/arb/cbb_arb_rr/cbb_arb_rr.v)
- 本目录文件：`arb_rr.sv`，模块名仍为 `CBB_ARB_RR`。
- 原版权：Copyright 2026 TeraSilicon, Inc.（特瑞思）。
- 许可：Apache-2.0；随附 [LICENSE](LICENSE)，复制自上游 LICENSE。

2026-12-05 核对的上游文件 blob SHA 为 `38fe3d860e438392d65f327444ac802b63ed9121`（文件对象标识，不是提交号）。本地 RTL 与该文件对比，忽略行尾空白差异后内容一致；文件名调整为学习脚本使用的 `arb_rr.sv`。原始版权和许可标识已保留。

`tb_uvm_arb_rr.sv` 为本学习项目的验证环境。上游提供的 RTL 不是本项目作者独立设计；当前仅验证四路、寄存器输出、开启停靠且停靠编号 0 的配置。
