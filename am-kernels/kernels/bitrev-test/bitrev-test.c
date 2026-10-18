#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define SPI_BASE 0x10001000u
#define SPI_TX  (*(volatile uint32_t *)(SPI_BASE + 0x00))
#define SPI_RX  (*(volatile uint32_t *)(SPI_BASE + 0x00))
#define SPI_CTRL (*(volatile uint32_t *)(SPI_BASE + 0x10))
#define SPI_DIV  (*(volatile uint32_t *)(SPI_BASE + 0x14))
#define SPI_SS   (*(volatile uint32_t *)(SPI_BASE + 0x18))

#define SPI_GO     (1u << 8)
#define SPI_TX_NEG (1u << 10)
#define SPI_ASS    (1u << 13)

static uint8_t spi_bitrev(uint8_t input) {
  // 高位先发：前 8 位输入数据，后 8 位占位，用于接收返回值。
  SPI_TX = (uint32_t)input << 8;
  SPI_DIV = 0;

  // 16 位传输，下降沿发送、上升沿接收，关闭中断，自动片选。
  // 先启用自动片选，再选择设备，确保传输开始前 SS 保持高电平。
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 16u;
  SPI_SS = 1u << 7;
  SPI_CTRL = SPI_ASS | SPI_TX_NEG | 16u | SPI_GO;

  while (SPI_CTRL & SPI_GO) {
    // GO_BSY 清零表示本次传输完成。
  }

  // 前 8 位无效，后 8 位是 bitrev 返回的结果。
  return (uint8_t)(SPI_RX & 0xffu);
}

int main(const char *args) {
  (void)args;

  // 连续测试所有 8 位输入，也检查两次传输之间是否正确复位。
  for (uint32_t input = 0; input < 256; input++) {
    uint8_t expected = 0;
    for (int bit = 0; bit < 8; bit++) {
      expected = (expected << 1) | ((input >> bit) & 1u);
    }

    if (spi_bitrev((uint8_t)input) != expected) {
      putstr("bitrev-test: FAIL\n");
      halt((int)input + 1);
    }
  }

  putstr("bitrev-test: PASS\n");
  return 0;
}
