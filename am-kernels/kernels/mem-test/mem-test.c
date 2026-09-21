// mem-test: 测试可写内存 (AM 的堆区) 的读写是否正确
#include <am.h>
#include <stddef.h>
#include <stdint.h>

// 出错时用 halt 报告:
//   code = (访问宽度 << 24) | (出错的字节偏移 & 0xffffff)
// 仿真会打 "HIT BAD TRAP at PC = ..., code: ...", 从 code 就能还原出错位置
static void fail(uintptr_t off, size_t width) {
  halt((int)((width << 24) | (off & 0xffffff)));
}

// ------------------------------ 8 位 ------------------------------
static void test_8(void) {
  volatile uint8_t *p = (volatile uint8_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t n = heap_len / 1;                      // 元素个数

  // 第一步: 依次写入
  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 1;
    p[i] = (uint8_t)(addr & 0xff);
  }

  // 第二步: 依次读回, 检查
  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 1;
    uint8_t expect = (uint8_t)(addr & 0xff);
    if (p[i] != expect) {
      fail(i * 1, 1);
    }
  }
}

// ------------------------------ 16 位 ------------------------------
static void test_16(void) {
  volatile uint16_t *p = (volatile uint16_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t n = heap_len / 2;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 2;
    p[i] = (uint16_t)(addr & 0xffff);
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 2;
    uint16_t expect = (uint16_t)(addr & 0xffff);
    if (p[i] != expect) {
      fail(i * 2, 2);
    }
  }
}

// ------------------------------ 32 位 ------------------------------
static void test_32(void) {
  volatile uint32_t *p = (volatile uint32_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t n = heap_len / 4;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 4;
    p[i] = (uint32_t)(addr & 0xffffffffu);
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 4;
    uint32_t expect = (uint32_t)(addr & 0xffffffffu);
    if (p[i] != expect) {
      fail(i * 4, 4);
    }
  }
}

// ------------------------------ 64 位 ------------------------------
static void test_64(void) {
  volatile uint64_t *p = (volatile uint64_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t n = heap_len / 8;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 8;
    p[i] = (uint64_t)addr;                      // 地址零扩展到 64 位
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 8;
    uint64_t expect = (uint64_t)addr;
    if (p[i] != expect) {
      fail(i * 8, 8);
    }
  }
}

// ------------------------------ main ------------------------------
int main(void) {
  test_8();
  test_16();
  test_32();
  test_64();
  return 0;
}
