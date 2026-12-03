# 从 Flash 加载 char-test 到 SRAM

```sh
make ARCH=riscv32e-ysyxsoc run
```

仿真环境初始化时会把 char-test 的机器码放到 Flash 偏移 0，
加载器的镜像仍然放在 MROM；加载器把它复制到 SRAM 的 `0x0f000400`。

加载器通过 SPI `flash_read()` 读取镜像，写入 SRAM 后调用入口。
本测试使用固定的 16 字节 char-test 镜像。

在 `(soc)` 中输入 `si 20000`，可以看到：

```text
flash-load-test: jump to SRAM
A
```

原始 char-test 输出 A 后一直循环，因此不会出现 GOOD TRAP。
当前镜像的循环地址为 `0x0f00040c`。
看到 SRAM 中的 PC 后输入 `q` 退出，仿真器返回非零是未触发 trap 的正常结果。
不要用 `c` 等它结束；程序本身不会主动结束。

当前仿真环境的 Flash 已预置为 char-test 镜像；
spi-flash-test 的固定数据测试需要单独恢复对应的测试数据。
