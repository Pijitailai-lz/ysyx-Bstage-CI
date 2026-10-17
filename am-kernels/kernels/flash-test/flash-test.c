#include <am.h>
#include <klib-macros.h>
#include <stddef.h>
#include <stdint.h>

#define FLASH_BASE ((uintptr_t)0x30000000u)

static void fail(int code) {
  putstr("flash-test: FAIL\n");
  halt(code);
}

int main(const char *args) {
  (void)args;

  volatile uint8_t  *flash8  = (volatile uint8_t  *)FLASH_BASE;
  volatile uint16_t *flash16 = (volatile uint16_t *)FLASH_BASE;
  volatile uint32_t *flash32 = (volatile uint32_t *)FLASH_BASE;

  if (flash32[0] != 0x44332211u) fail(1);
  if (flash16[0] != 0x2211u)     fail(2);
  if (flash16[1] != 0x4433u)     fail(3);
  if (flash8[0] != 0x11u)        fail(4);
  if (flash8[1] != 0x22u)        fail(5);
  if (flash8[2] != 0x33u)        fail(6);
  if (flash8[3] != 0x44u)        fail(7);

  putstr("flash-test: PASS\n");
  return 0;
}
