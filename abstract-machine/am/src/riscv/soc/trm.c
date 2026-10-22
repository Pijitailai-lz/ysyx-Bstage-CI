#include <am.h>
#include <klib-macros.h>
#include <klib.h>          // memcpy / memset (bootloader 用)

#define UART_BASE 0x10000000L
#define UART_TX  0
#define UART_LCR 3
#define UART_DLL 0
#define UART_DLM 1
#define UART_LSR 5
#define UART_THRE (1 << 5)


extern char _heap_start;
extern char _heap_end;

extern char _data_start, _data_end, _data_lma;   // 数据段: PSRAM 地址 / PSRAM 结尾 / Flash 里的初值
extern char _bss_start, _bss_end;                // .bss 的范围
int main(const char *args);


Area heap = RANGE(&_heap_start, &_heap_end);
static const char mainargs[MAINARGS_MAX_LEN] = TOSTRING(MAINARGS_PLACEHOLDER); // defined in CFLAGS

void putch(char ch) {
  while ((*(volatile uint8_t *)(UART_BASE + UART_LSR) & UART_THRE) == 0) {
    // 等待发送队列变空
  }
  *(volatile uint8_t *)(UART_BASE + UART_TX) = ch;//
}

void halt(int code) {
  asm volatile("mv a0, %0" : : "r"(code));
  asm volatile("ebreak");
  while (1);
}

// 读出只读的机器标识 CSR，用于在串口上确认当前运行的 NPC 身份。
static uint32_t read_mvendorid(void) {
  uint32_t value;
  asm volatile("csrr %0, 0xf11" : "=r"(value));
  return value;
}

static uint32_t read_marchid(void) {
  uint32_t value;
  asm volatile("csrr %0, 0xf12" : "=r"(value));
  return value;
}

void _trm_init() {
  memcpy(&_data_start, &_data_lma, &_data_end - &_data_start);   // 数据段: Flash -> PSRAM
  memset(&_bss_start, 0, &_bss_end - &_bss_start);               // .bss 清零

    // 1. 打开 DLAB，允许访问除数寄存器
  *(volatile uint8_t *)(UART_BASE + UART_LCR) = 0x80;

  // 2. 设置除数低 8 位
  *(volatile uint8_t *)(UART_BASE + UART_DLL) = 0x01;

  // 3. 设置除数高 8 位
  *(volatile uint8_t *)(UART_BASE + UART_DLM) = 0x00;

  // 4. 关闭 DLAB，恢复 8N1 格式
  *(volatile uint8_t *)(UART_BASE + UART_LCR) = 0x03;

  uint32_t vendorid = read_mvendorid();
  uint32_t marchid  = read_marchid();
  printf("mvendorid = 0x%08x\n", (unsigned)vendorid);
  printf("marchid   = %u\n", (unsigned)marchid);

  int ret = main(mainargs);
  halt(ret);
}
