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

// bootloader 用的符号 (在 linker_soc.ld 里定义)
extern char _data_start, _data_end, _data_lma;   // 数据段: SRAM 地址 / SRAM 结尾 / MROM 里的初值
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

void _trm_init() {
  memcpy(&_data_start, &_data_lma, &_data_end - &_data_start);   // 数据段: MROM -> SRAM
  memset(&_bss_start, 0, &_bss_end - &_bss_start);               // .bss 清零

    // 1. 打开 DLAB，允许访问除数寄存器
  *(volatile uint8_t *)(UART_BASE + UART_LCR) = 0x80;

  // 2. 设置除数低 8 位
  *(volatile uint8_t *)(UART_BASE + UART_DLL) = 0x01;

  // 3. 设置除数高 8 位
  *(volatile uint8_t *)(UART_BASE + UART_DLM) = 0x00;

  // 4. 关闭 DLAB，恢复 8N1 格式
  *(volatile uint8_t *)(UART_BASE + UART_LCR) = 0x03;

  int ret = main(mainargs);
  halt(ret);
}
