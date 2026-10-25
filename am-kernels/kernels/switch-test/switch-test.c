#include <am.h>
#include <klib.h>
#include <stdint.h>

#define GPIO_BASE 0x10002000u
#define GPIO_SW   0x04u

#define SWITCH_PASSWORD 0xa5a5u

int main(const char *args) {
  (void)args;
  ioe_init();

  volatile uint32_t *switches = (volatile uint32_t *)(GPIO_BASE + GPIO_SW);
  const uint16_t password = (uint16_t)SWITCH_PASSWORD;

  printf("switch-test: set SW15..SW0 to 0x%04x\n", (unsigned)password);
  while ((*switches & 0xffffu) != password) {
  }

  printf("switch-test: PASS, value = 0x%04x\n",
         (unsigned)(*switches & 0xffffu));
  return 0;
}
