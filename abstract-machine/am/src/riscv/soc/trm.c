#include <am.h>
#include <klib-macros.h>
#include <klib.h>          // memcpy / memset (bootloader 用)

#define UART_BASE 0x10000000L
#define UART_TX   0

extern char _heap_start;
extern char _heap_end;

// bootloader 用的符号 (在 linker_soc.ld 里定义)
extern char _data_start, _data_end, _data_lma;   // 数据段: SRAM 地址 / SRAM 结尾 / MROM 里的初值
extern char _bss_start, _bss_end;                // .bss 的范围
int main(const char *args);


Area heap = RANGE(&_heap_start, &_heap_end);
static const char mainargs[MAINARGS_MAX_LEN] = TOSTRING(MAINARGS_PLACEHOLDER); // defined in CFLAGS

void putch(char ch) {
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
  int ret = main(mainargs);
  halt(ret);
}
