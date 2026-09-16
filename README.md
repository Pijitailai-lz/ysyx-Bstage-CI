# "一生一芯"工程项目

本仓库是你的"一生一芯" (ysyx) 工作区，作业与设计源码已内联提交，clone 即可用：

- `abstract-machine` / `am-kernels` / `nemu` / `npc` / `nvboard` — 阶段作业，源码已内联
- `ysyxSoC` — SoC 设计源码（`src`/`perip`/`spec`/...）；`rocket-chip` 与 `firtool` 等大依赖被 `.gitignore`，由 `make dev-init` 补齐
- `E` — 自定义实验，含 `E4`(EMU 实验) 与 `E5`(nvboard 自定义板卡 nv1~nv8)

## 在新电脑上开始工作

```bash
git clone git@github.com:Pijitailai-lz/ysyx_25110284.git && cd ysyx-workbench
source ./setup.sh            # 设环境变量 + 装依赖 + 下工具链 + 补齐 external 仓库 + 自动 make dev-init
cd nemu && make menuconfig   # 首次：选择目标架构(riscv32/riscv64)
```

之后即可在 `nemu`/`npc` 下 `make` 编译、在 `nvboard` 下编译板卡，或在 `ysyxSoC` 下 `make verilog` 生成 SoC。

## 环境

`source ./setup.sh` 会：

- 设置 `YSYX_HOME`、`NEMU_HOME`、`AM_HOME`、`NPC_HOME`、`NVBOARD_HOME`
- 在 Ubuntu/Debian 上安装缺失依赖（build-essential、riscv64 工具链、SDL2、readline 等）
- 下载 OSS CAD Suite（Verilator / Yosys）到 `.tools/`
- 下载并编译 Capstone（NEMU 用）
- 补齐 `yosys-sta`（含 iEDA + PDK）与 `rt-thread-am`（NPC RTT 目标）
- 当 `ysyxSoC` 缺 `rocket-chip`/`firtool`（被 gitignore）时，自动执行 `cd ysyxSoC && make dev-init` 补齐

仅检查环境而不安装依赖：

```bash
source ./setup.sh --check
```

## 说明

`init.sh` 是早期"一次性从 NJU 克隆各子项目"的脚本。现在各子项目已内联进仓库，`init.sh` 基本不再需要；环境初始化请使用 `setup.sh`。

[lecture note]: https://ysyx.oscc.cc/docs/
