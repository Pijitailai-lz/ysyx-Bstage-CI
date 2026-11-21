#include <am.h>

#define UART_TX 0x10000000

int main(void) {
  asm volatile(
      "li a0, 0\n"
      "li a1, %0\n"
      "li t1, 0x41\n"
      "la a2, again\n"
      "li t2, 0x00008067\n"
      "again:\n"
      "sb t1, (a1)\n"
      "sw t2, (a2)\n"
      "fence.i\n"
      "j again\n"
      :
      : "i"(UART_TX)
      : "a0", "a1", "a2", "t1", "t2", "memory");

  return 0;
}
