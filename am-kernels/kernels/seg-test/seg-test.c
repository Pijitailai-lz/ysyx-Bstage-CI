#include <am.h>
#include <klib.h>
#include <stdint.h>

#define GPIO_BASE 0x10002000u
#define GPIO_SEG  0x08u

static uint32_t read_marchid(void) {
  uint32_t value;
  asm volatile("csrr %0, 0xf12" : "=r"(value));
  return value;
}

static uint32_t to_decimal_segments(uint32_t value) {
  uint32_t packed = 0;

  for (int i = 0; i < 8; i++) {
    packed |= (value % 10) << (i * 4);
    value /= 10;
  }
  return packed;
}

int main(const char *args) {
  (void)args;
  ioe_init();

  volatile uint32_t *seg = (volatile uint32_t *)(GPIO_BASE + GPIO_SEG);
  uint32_t student_id = read_marchid();
  uint32_t decimal_segments = to_decimal_segments(student_id);

  *seg = decimal_segments;
  if (*seg != decimal_segments) {
    printf("seg-test: FAIL, expected 0x%08x, got 0x%08x\n",
           (unsigned)decimal_segments, (unsigned)*seg);
    return 1;
  }

  printf("seg-test: student ID = %u\n", (unsigned)student_id);
  return 0;
}
