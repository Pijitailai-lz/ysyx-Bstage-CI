# SoC 仿真：从 Flash 启动

- CPU 复位 PC：`0x30000000`，经 XIP 状态机和 SPI 从 Flash 取指。
- 命令行的 `.bin` 由 `soc_load_image()` 装入 Flash 偏移 0，容量为 1 MiB，未覆盖处填 `0xff`。不再写死 char-test 机器码。
- 链接脚本 `abstract-machine/scripts/linker_soc.ld` 将代码和只读数据放在 Flash；`.data` 的 VMA 在 SRAM、LMA 在 Flash。
- TRM 从 Flash 复制 `.data` 到 SRAM，清零 `.bss`，初始化 UART 后执行 `main()`。堆和栈仍使用 8 KiB SRAM。
- MROM 硬件和 DPI 接口保留，但不再存放启动镜像。正常启动应看到 `MROM 0 reads`、首次访问 `0x30000000`。
- DiffTest 使用原有 API 同步 Flash 内容及 CPU PC，NEMU 将 Flash 当普通只读存储器处理，不模拟 SPI 时序。

## 运行

```sh
cd am-kernels/kernels/hello
make ARCH=riscv32e-ysyxsoc run
```

在 `(soc)` 输入 `c` 运行，结束后输入 `q`。每次 `c` 最多执行 1 亿周期；尚未结束时可以再次输入 `c`。

CoreMark 默认 1000 次迭代，在 SPI XIP 下很慢。先进行单次功能检查：

```sh
cd am-kernels/benchmarks/coremark
make ARCH=riscv32e-ysyxsoc ITERATIONS=1 run
```

可以输入 `si 1000000000` 给出更长的周期预算。单次迭代只验证功能，不用于报告正式性能分数。CoreMark 每次构建都会重新编译自身源文件，确保 ITERATIONS 参数生效。

早期 flash-test、spi-flash-test、flash-load-test、xip-test、xip-exec-test 使用固定的 Flash 测试数据或两阶段启动布局，属于前面练习的快照，不适用于当前单镜像 Flash 启动方式。
