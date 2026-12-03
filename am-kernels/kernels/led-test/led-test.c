#include <am.h>
#include <klib-macros.h>
#include <stdint.h>

#define GPIO_BASE 0x10002000u
#define GPIO_LED  0x00u
#define LED_DELAY_US 20000u

static void delay_us(uint32_t delay) {
  uint64_t start = io_read(AM_TIMER_UPTIME).us;
  while (io_read(AM_TIMER_UPTIME).us - start < delay) {
  }
}

int main(const char *args) {
  (void)args;
  ioe_init();

  volatile uint32_t *led = (volatile uint32_t *)(GPIO_BASE + GPIO_LED);
  uint16_t value = 1;

  putstr("led-test: LD0 -> LD15\n");
  for (int step = 0; step < 16 * 3; step++) {
    *led = value;
    if ((*led & 0xffffu) != value) {
      putstr("led-test: FAIL\n");
      return 1;
    }

    delay_us(LED_DELAY_US);
    value <<= 1;
    if (value == 0) {
      value = 1;
    }
  }

  *led = 0;
  putstr("led-test: PASS\n");
  return 0;
}
