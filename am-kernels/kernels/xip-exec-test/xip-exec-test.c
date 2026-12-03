#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define FLASH_ENTRY 0x30000000u

int main(const char *args) {
  (void)args;

  putstr("xip-exec-test: jump to flash\n");

  // Flash 偏移 0 已经预置 char-test 的机器码。
  // 通过函数指针跳转后，CPU 的 IFU 会从 0x30000000 取指。
  void (*entry)(void) = (void (*)(void))(uintptr_t)FLASH_ENTRY;
  entry();

  // char-test 输出 A 后死循环，正常情况下不会返回。
  halt(1);
  return 0;
}
