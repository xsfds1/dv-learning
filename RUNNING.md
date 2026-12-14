# 运行说明

需要 Linux、Bash、VCS（支持 UVM 1.2）及有效工具环境。查看波形还需要 Verdi/FSDB；覆盖报告需要 URG。工具、许可证、UVM 库和仿真产物不包含在仓库中。

## FIFO

进入本仓库的 `fifo-uvm` 目录后执行：

```bash
bash run.sh
bash run.sh run 5
bash run.sh report 1
bash run.sh wave 1
```

依次为默认仿真、seed 5、seed 1 覆盖报告、seed 1 波形。可选测试为 fifo_test、fifo_smoke_test、fifo_write_test，例如 `bash run.sh run 1 fifo_smoke_test`。

每次在 `~/vcs_build/dv_learning/fifo_uvm` 下创建独立目录。此仓库入口已做 Bash 语法和模拟流程检查，尚待实际 VCS 运行确认；原学习工程的历史通过结果不替代新入口验证。

## APB 与仲裁器

先进入本仓库对应的源码子目录，以下是基础编译与仿真方式，不依赖个人的 run 快捷命令。

| 当前源码目录 | 设置 lab |
| --- | --- |
| apb-uvm | `lab=apb` |
| arb-uvm | `lab=arb_rr` |

以 APB 为例，在 `apb-uvm` 目录执行；仲裁器在 `arb-uvm` 目录执行并把第一行改为 `lab=arb_rr`：

```bash
lab=apb
source_dir="$(pwd -P)"
mkdir -p "$HOME/vcs_build/dv_learning"
build_dir="$(mktemp -d "$HOME/vcs_build/dv_learning/${lab}.XXXXXX")" || exit 1
cd "$build_dir" || exit 1
vcs -full64 -sverilog -timescale=1ns/1ps -ntb_opts uvm-1.2 \
    -debug_access+r -top "tb_uvm_${lab}" "+incdir+$source_dir" \
    "$source_dir/${lab}.sv" "$source_dir/tb_uvm_${lab}.sv" \
    -o simv -l compile.log && \
./simv +ntb_random_seed=1 -l seed_1.log
```

APB 默认测试会执行 RAL 和虚拟序列。编译选项 `-debug_access+r` 为后门 `peek()` 提供 HDL 读取权限。可在 `seed_1.log` 中查看 `[RAL] BACKDOOR PASS` 和两条 `[VIR] VIRTUAL PASS`，并核对下文列出的错误信息与 UVM 汇总。

编译失败时不会继续运行旧可执行文件。成功编译后，在同一构建目录可用 `./simv +ntb_random_seed=2 -l seed_2.log` 更换 seed；修改源码后重新编译。

这些命令只提供基本仿真，不生成波形或覆盖报告。检查仿真退出状态、完整日志、UVM_ERROR/UVM_FATAL 汇总及 SVA、Fatal/Error 信息；功能覆盖率本身不是 PASS 的充分条件。本次文档整理未在 VCS 中重新运行 APB 或仲裁器。

现有学习环境的多 seed Shell/Python 回归工具含个人路径依赖，本次未作为可移植脚本收录。
