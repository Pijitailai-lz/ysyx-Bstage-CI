# 一生一芯项目 · 现状说明

> 作者：李哲（ysyx_25110284） · 分支：`B_stage` · 更新：2026-09-10

---

## 一、这个项目在做什么

**一生一芯（ysyx）是"从零造一颗 RISC-V 处理器"的工程项目。** 整体分为两大块：

1. **NPC**：自己写的 RISC-V 处理器（Verilog，五级流水）。
2. **ysyxSoC**：官方提供的 SoC 框架（含总线、外设、存储控制器）。

**当前所处阶段（B 阶段）的目标**：把**自研的 NPC 处理器接进 ysyxSoC**，让 CPU 通过 AXI4 总线访问 SoC 的存储与外设，
从而在"真实 SoC 环境"里跑起程序——这是通往后端综合（STA）与最终流片（D 阶段）的必经一步。

CPU 顶层模块名 / 文件名统一为 **`ysyx_25110284`**（按官方命名规范）。

---

## 二、仓库结构

| 目录 | 说明 | 是否入库 |
|---|---|---|
| `npc/` | ⭐ 自研处理器 RTL + Verilator 仿真测试台 | 内联（源码） |
| `ysyxSoC/` | ⭐ SoC 框架（设计源码 + 外设 RTL） | 内联（源码） |
| `nemu/` | NEMU 模拟器（difftest 参考模型） | 内联 |
| `abstract-machine/` | AM 抽象机（程序运行环境） | 内联 |
| `am-kernels/` | 测试程序（hello / cpu-tests / microbench…） | 内联 |
| `nvboard/` | 虚拟开发板（库）+ 自定义板卡 | 内联 |
| `E/` | 自定义实验（`E4` EMU 实验、`E5` 板卡） | 内联 |
| `fceux-am` / `riscv-arch-test-am` / `rt-thread-am` / `yosys-sta` | 外部工具/测试集 | 外部（gitignore） |

---

## 三、已经做了什么

### 1. 仓库整理
- 把 `am-kernels` / `nvboard` / `ysyxSoC` 等**内联进仓库**（源码入库），大依赖（rocket-chip、firtool、yosys-sta 等）保持 gitignore。
- 整理 `E/` 目录、更新 `README.md`、适配 `setup.sh`（新电脑 `clone + source setup.sh` 即可开工）。

### 2. CPU 集成进 ysyxSoC
- **顶层改名为 `ysyx_25110284`**（模块 + 文件），并同步所有引用（Makefile、csrc 类名、AM 平台脚本）。
- **内部模块统一命名**为 `ysyx_25110284_<模块名>`：
  `IFU` / `IDU` / `EXU` / `LSU` / `WBU`（五级流水）、`CSR` / `RegisterFile` / `AXI_Interconnect` / `AXI_CLINT` / `Memory`。
- **去掉 CPU 内部的 AXI4-Lite SRAM 和 UART**（改用 ysyxSoC 的存储与 UART），**保留 CLINT**（流片工程需要）。
- 更新 `ysyxSoC/src/CPU.scala` 里 BlackBox 的占位名 → `ysyx_25110284`，重新生成 `ysyxSoCFull.v`。

### 3. 仿真目标切换（Kconfig）
`npc/menuconfig` 里可选**仿真目标**：

| 目标 | verilator 宏 | 顶层 | 存储 | 说明 |
|---|---|---|---|---|
| `riscv32e-npc` | `-DNPC_TARGET` | `ysyx_25110284` | 内部 DPI `Memory` | 独立仿真 CPU |
| `ysyxSoC` | `-DSOC_TARGET` | `ysyxSoCFull` | SoC 自带存储 | 集成到 SoC |

配套改动：Makefile 按目标切换 `TOPNAME` / `VSRCS` / `CSRCS` / `SIM_INC` / `OBJ_DIR` / include 路径；去掉旧的 `ifdef NPC_SIM` 与 `USE_EXTERNAL` 参数。

### 4. SoC 专用仿真环境（`npc/csrc_soc/`）
两个目标的测试台完全独立：`csrc/` 只服务 NPC 独立仿真，`csrc_soc/` 只服务 SoC 仿真，互不干扰。

| 文件 | 作用 |
|---|---|
| `soc.h` | 顶层类型、地址映射宏、全局变量声明、测试台函数声明 |
| `main.cpp` | 参数解析、外部引脚置位、复位、收尾判定（GOOD/BAD TRAP）|
| `cpu-exec.cpp` | `soc_eval` / `cycle_once` / `soc_tick` / `soc_reset` / `soc_execute_n_times` |
| `sdb.cpp` | 简易调试器：`si [N]` 单步 / 多步，`c` 执行到底（Ctrl-D 退出）|
| `mem.cpp` | `soc_load_image` + `mrom_read` / `flash_read` 的 DPI-C 桩（待实现）|

`si` 能打印 PC 是因为 Makefile 里有 `--public-flat-rw`，可以按层级名直接读 CPU 内部信号：
`top->rootp->ysyxSoCFull__DOT__asic__DOT__cpu__DOT__cpu__DOT__pc`（需要 include `VysyxSoCFull___024root.h`，
与 NPC 的 `difftest.cpp` 同一套路）。层级名由生成的 `ysyxSoCFull.v` 决定，重新生成后若结构变化需同步修改。

### 5. 接入 ysyxSoC（讲义 12 步）—— 全部完成

| # | 步骤 | 状态 |
|---|---|---|
| 1 | AXI4-Lite 扩展到完整 AXI4 | ✅ |
| 2 | 顶层接口命名/方向/位宽与 `spec/cpu-interface.md` 完全一致 | ✅ 58 个信号名逐一对齐，无多无缺 |
| 3 | `ysyxSoC/perip` 下所有 `.v` 进 Verilog 文件列表 | ✅ |
| 4 | `uart16550/rtl`、`spi/rtl` 进 include 搜索路径 | ✅ |
| 5 | `--timescale "1ns/1ns"` + `--no-timing` | ✅ |
| 6 | `ysyxSoC/build/ysyxSoCFull.v` 进文件列表 | ✅ |
| 7 | `ysyxSoCFull` 设为 verilator 顶层模块 | ✅ |
| 8 | `ysyx_00000000` 改名为 `ysyx_25110284`；不含 SRAM/UART，保留 CLINT | ✅ |
| 9 | `flash_read` / `mrom_read` 桩 | ✅ |
| 10 | `Verilated::commandArgs(argc, argv)` | ✅ |
| 11 | verilator 编译出仿真可执行文件 | ✅ 无组合回环 |
| 12 | 开始仿真：进入主循环，但无有效输出 | ✅ 现象已复现（见第四节）|

### 6. 其他
- **NPC 独立仿真验证通过**：`make hello` → `HIT GOOD TRAP`，difftest 正常。
- **踩过的坑（verilator PCH）**：SoC 侧不能给 C++ 测试台传 `-include autoconf.h`。GCC 只把编译单元里**第一个** `-include` 的文件当 PCH 候选，而 verilator 会自动把 `VysyxSoCFull__pch.h.fast` 追加在最后，被抢走资格后 GCC 转而去找一个从不生成的裸文件 `VysyxSoCFull__pch.h.slow` 而报错。所以 Makefile 里 `-include autoconf.h` 只给 NPC 侧（`csrc_soc/` 不依赖任何 Kconfig 宏）。

---

## 四、当前状态：能编译、能进主循环，但没有输出

SoC 仿真跑起来后，收尾打印：

```
SoC memory access: MROM 0 reads, flash 0 reads
Simulation stopped: no trap reached, 100000000 cycles simulated.
```

`0 reads` 说明 CPU **一条指令都没取到**，问题卡在第一次取指之前。两个原因：

**① 复位 PC 落在空模型上（直接原因）**
`npc/vsrc/IFU.v` 复位 PC = `32'h80000000`。在 ysyxSoC 的地址表里 `0x80000000` 是 **PSRAM**，而
`ysyxSoC/perip/psram/psram.v` 只有一句 `assign dio = 4'bz`——是个空壳，永远不会返回数据。
于是 CPU 复位后的第一次取指就在 PSRAM 上挂死，MROM / flash 一次都没被访问过。

**② 地址译码表还没跟上（改完 PC 会立刻撞上）**
`npc/vsrc/AXI_Interconnect.v` 的 `is_mem_addr` 仍是 NPC 独立仿真时期的地址表，只认
`≥0x8000_0000`、`0x1000_0000`（UART）、`0x1000_0100/0104`（VGA）。
SoC 的 `0x2000_0000`(MROM)、`0x3000_0000`(flash)、`0x0f00_0000`(SRAM) 会被译码成 `TARGET_ERR`，
请求根本送不到 SoC 总线。

**调试入口**：SoC 测试台带一个简易调试器（`csrc_soc/sdb.cpp`），`build/ysyxSoCFull <image.bin>` 启动后进入 `(soc)` 命令行。
用 `si N` 逐拍看 PC 变化可以确认上面的挂死现象。注意 `c` 在取指卡死期间会跑满 `MAX_CYCLES`（1 亿拍），
实测吞吐约 42 万拍/秒，也就是要等大约 4 分钟才返回。

---

## 五、下一步（下一道题）

按讲义顺序，从"MROM 能取到第一条指令"开始：

1. **MROM 取指**：复位 PC 改为 `0x2000_0000`，实现 `mrom_read`（返回一条 ebreak），确认能停下来。
2. **输出第一个字符**：让程序写 UART 的 THR (`0x1000_0000`)。注意 UART 的输出不是从引脚取，
   而是 `ysyxSoC/perip/uart16550/rtl/uart_tfifo.v` 里的 `$write("%c", data_in)` 直接打到终端；
   单字符不换行还需要 verilator 的 `--autoflush`。
3. **SRAM 放栈**：`0x0f00_0000 ~ 0x0f00_1fff`（仅 8KB），栈和变量要放进去。
4. **加 AM 平台** `riscv32e-ysyxsoc`。
5. **跑 cpu-tests**，逐步验证 CPU 在 SoC 环境下的正确性。
6. **NEMU 补 MROM/SRAM 模型**，恢复 difftest。

---

## 六、已知没用到的代码（待决定是否清理）

对 `npc/csrc_soc/` 的审计结果：

| 位置 | 现状 | 性质 |
|---|---|---|
| `soc_read_word` 声明（soc.h:41） | 声明了，定义与调用都在注释里 | 悬空声明 |
| `UART_BASE`/`MROM_BASE`/`PSRAM_BASE`/`SDRAM_BASE` | 出现次数 = 1，只有 `#define` 自身 | 目前是纯文档 |
| `IMG_BASE`（soc.h:24） | 唯一用处在被注释的 `soc_read_word` 里 | 同上 |
| `g_mrom_reads`/`g_flash_reads`/`g_first_read_addr` | 定义是活的，但唯一赋值处在注释里 | 恒为 0 |

另：`mem.cpp` 用了 `assert` 但 `soc.h` 未 `#include <cassert>`（目前靠 `verilated.h` 间接引入，脆弱）。

地址宏那组建议留着——下一题就要用，比重新查 `SoC.scala` 划算。

---


## 七、关键命令 / 环境

```bash
# 新电脑初始化（详见 README.md）
git clone git@github.com:Pijitailai-lz/ysyx_25110284.git && cd ysyx-workbench
source ./setup.sh          # 环境变量 + 依赖 + 工具链 + 自动补齐 ysyxSoC 依赖
cd nemu && make menuconfig # 首次：选架构

# 选择仿真目标
cd npc && make menuconfig  # riscv32e-npc 或 ysyxSoC

# 编译 + 跑 NPC 仿真
cd npc && make             # 生成 build/ysyx_25110284 (或 build/ysyxSoCFull)
cd npc && make hello       # 编译并运行 hello（含 difftest）

# 生成 SoC 顶层 RTL
cd ysyxSoC && make dev-init && make verilog   # 产出 build/ysyxSoCFull.v
```

**远程仓库**：`my-repo` = `git@github.com:Pijitailai-lz/ysyx_25110284.git`（分支 `B_stage`）。

**本文档**：位于仓库根目录。根 `.gitignore` 用 `*` 忽略一切，本文档已在白名单里显式放行（`!PROJECT_STATUS.md`），
与 `README.md`、`Makefile`、`setup.sh` 同级对待。
