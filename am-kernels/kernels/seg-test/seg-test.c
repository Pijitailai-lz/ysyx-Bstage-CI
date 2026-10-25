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

int main(const char *args) {
  (void)args;
  ioe_init();

  volatile uint32_t *seg = (volatile uint32_t *)(GPIO_BASE + GPIO_SEG);
  uint32_t student_id = read_marchid();

  *seg = student_id;
  if (*seg != student_id) {
    printf("seg-test: FAIL, expected 0x%08x, got 0x%08x\n",
           (unsigned)student_id, (unsigned)*seg);
    return 1;
  }

  printf("seg-test: marchid = 0x%08x\n", (unsigned)student_id);
  return 0;
}
