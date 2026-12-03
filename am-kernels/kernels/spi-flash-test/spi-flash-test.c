#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define SPI_BASE 0x10001000u
#define SPI_TX0  (*(volatile uint32_t *)(SPI_BASE + 0x00))
#define SPI_TX1  (*(volatile uint32_t *)(SPI_BASE + 0x04))
#define SPI_RX0  (*(volatile uint32_t *)(SPI_BASE + 0x00))
#define SPI_CTRL (*(volatile uint32_t *)(SPI_BASE + 0x10))
#define SPI_DIV  (*(volatile uint32_t *)(SPI_BASE + 0x14))
#define SPI_SS   (*(volatile uint32_t *)(SPI_BASE + 0x18))

#define SPI_GO     (1u << 8)
#define SPI_TX_NEG (1u << 10)
#define SPI_ASS    (1u << 13)

// addr 是 Flash 内部的 24 位字节偏移，不包含 0x30000000。
// 当前 Flash 仿真后端按 4 字节对齐读取，本测试使用对齐地址。
uint32_t flash_read(uint32_t addr) {
  // 高位先传：TX1 放 8 位命令和 24 位地址，TX0 放接收期间的占位数据。
  SPI_TX1 = 0x03000000u | (addr & 0x00ffffffu);
  SPI_TX0 = 0;
  SPI_DIV = 0;

  // 64 位传输：下降沿发送、上升沿接收，高位先传，关闭中断。
  // 先启用自动片选，再选择第 0 路 Flash。
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 64u;
  SPI_SS = 1u << 0;
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 64u | SPI_GO;

  while (SPI_CTRL & SPI_GO) {
    // 等待 32 位命令/地址和 32 位返回数据传输完毕。
  }

  uint32_t data = SPI_RX0;

  // Flash 按地址从低到高返回字节：11 22 33 44。
  // 高位先收得到 0x11223344，转换成 RISC-V 小端字 0x44332211。
  return ((data & 0x000000ffu) << 24) |
         ((data & 0x0000ff00u) << 8)  |
         ((data & 0x00ff0000u) >> 8)  |
         ((data & 0xff000000u) >> 24);
}

static void fail(int code) {
  putstr("spi-flash-test: FAIL\n");
  halt(code);
}

int main(const char *args) {
  (void)args;

  // 仿真环境预置 flash[0..3] = 11 22 33 44，其余字节为 ff。
  if (flash_read(0x000000u) != 0x44332211u) fail(1);
  if (flash_read(0x000004u) != 0xffffffffu) fail(2);
  if (flash_read(0x000100u) != 0xffffffffu) fail(3);
  if (flash_read(0x010000u) != 0xffffffffu) fail(4);
  if (flash_read(0x0ffffcu) != 0xffffffffu) fail(5);
  if (flash_read(0x000000u) != 0x44332211u) fail(6);

  putstr("spi-flash-test: PASS\n");
  return 0;
}
