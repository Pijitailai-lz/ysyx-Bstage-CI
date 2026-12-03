#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define FLASH_BASE 0x30000000u

static void fail(int code) {
  putstr("xip-test: FAIL\n");
  halt(code);
}

int main(const char *args) {
  (void)args;

  volatile uint32_t *flash = (volatile uint32_t *)FLASH_BASE;

  if (flash[0] != 0x100007b7u) fail(1);
  if (flash[1] != 0x04100713u) fail(2);
  if (flash[2] != 0x00e78023u) fail(3);
  if (flash[3] != 0x0000006fu) fail(4);

  putstr("xip-test: PASS\n");
  return 0;
}
