#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define SPI_TX0  (*(volatile uint32_t *)(0x10001000u + 0x00))
#define SPI_TX1  (*(volatile uint32_t *)(0x10001000u + 0x04))
#define SPI_RX0  (*(volatile uint32_t *)(0x10001000u + 0x00))
#define SPI_CTRL (*(volatile uint32_t *)(0x10001000u + 0x10))
#define SPI_DIV  (*(volatile uint32_t *)(0x10001000u + 0x14))
#define SPI_SS   (*(volatile uint32_t *)(0x10001000u + 0x18))

#define SPI_GO     (1u << 8)
#define SPI_TX_NEG (1u << 10)
#define SPI_ASS    (1u << 13)

uint32_t flash_read(uint32_t addr) {
  SPI_TX1 = 0x03000000u | (addr & 0x00ffffffu);
  SPI_TX0 = 0;
  SPI_DIV = 0;
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 64u;
  SPI_SS = 1u << 0;
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 64u | SPI_GO;
  while (SPI_CTRL & SPI_GO) {
  }

  uint32_t data = SPI_RX0;
  return ((data & 0x000000ffu) << 24) |
         ((data & 0x0000ff00u) << 8)  |
         ((data & 0x00ff0000u) >> 8)  |
         ((data & 0xff000000u) >> 24);
}

int main(const char *args) {
  (void)args;
  volatile uint8_t *sram = (volatile uint8_t *)0x0f000400u;

  // 不覆盖高地址的栈，本测试固定加载 16 字节的 char-test 镜像。
  if (0x0f000400u + 16u > 0x0f001000u) {
    putstr("flash-load-test: image too large\n");
    halt(1);
  }

  for (uint32_t off = 0; off < 16u; off += 4) {
    uint32_t data = flash_read(off);
    // 拆成字节写入，镜像不足 4 字节的尾部也不会越界。
    for (uint32_t byte = 0; byte < 4 && off + byte < 16u; byte++) {
      sram[off + byte] = (uint8_t)(data >> (8 * byte));
    }
  }

  putstr("flash-load-test: jump to SRAM\n");

  // 当前 CPU 没有指令缓存，写入 SRAM 后可直接从该地址取指。
  void (*entry)(void) = (void (*)(void))(uintptr_t)0x0f000400u;
  entry();

  // 原始 char-test 打印 A 后死循环，不应该返回。
  halt(2);
  return 0;
}
