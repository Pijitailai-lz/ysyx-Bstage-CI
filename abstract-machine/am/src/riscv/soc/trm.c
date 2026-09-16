#include <am.h>
#include <klib-macros.h>

#define UART_BASE 0x10000000L
#define UART_TX   0

extern char _heap_start;
extern char _heap_end;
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
  int ret = main(mainargs);
  halt(ret);
}
