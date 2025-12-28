#include <am.h>
#include <klib.h>
#include <klib-macros.h>

#if !defined(__ISA_NATIVE__) || defined(__NATIVE_USE_KLIB__)
static unsigned long int next = 1;

int rand(void) {
  // RAND_MAX assumed to be 32767
  next = next * 1103515245 + 12345;
  return (unsigned int)(next/65536) % 32768;
}

void srand(unsigned int seed) {
  next = seed;
}

int abs(int x) {
  return (x < 0 ? -x : x);
}

int atoi(const char* nptr) {
  int x = 0;
  while (*nptr == ' ') { nptr ++; }
  while (*nptr >= '0' && *nptr <= '9') {
    x = x * 10 + *nptr - '0';
    nptr ++;
  }
  return x;
}

/* void *malloc(size_t size) {
  // On native, malloc() will be called during initializaion of C runtime.
  // Therefore do not call panic() here, else it will yield a dead recursion:
  //   panic() -> putchar() -> (glibc) -> malloc() -> panic()
#if !(defined(__ISA_NATIVE__) && defined(__NATIVE_USE_KLIB__))
  panic("Not implemented");
#endif
  return NULL; 
}   */



extern Area heap;

static uintptr_t cur = 0;
void *malloc(size_t size) {
  if (cur == 0) {
    cur = (uintptr_t)heap.start;
  }

  // 8 字节对齐
  cur = (cur + 7) & ~((uintptr_t)7);

  void *ret = (void *)cur;
  cur += size;

  // 可选：越界检查
  if (cur > (uintptr_t)heap.end) {
    return NULL;
  }

  return ret;
}

void free(void *ptr) {
   (void)ptr;
}

#endif
