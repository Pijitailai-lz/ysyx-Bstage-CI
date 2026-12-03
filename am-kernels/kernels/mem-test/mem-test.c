// mem-test: 测试 AM 堆区、PSRAM 和 SDRAM 的读写是否正确
#include <am.h>
#include <klib.h>
#include <stddef.h>
#include <stdint.h>

#define PSRAM_TEST_SIZE (4u * 1024u)
#define SDRAM_BASE      0xa0000000u
#define SDRAM_SIZE      0x02000000u
#define SDRAM_EDGE_TEST_SIZE (4u * 1024u)

// 出错时用 halt 报告:
//   code = (访问宽度 << 24) | (出错的字节偏移 & 0xffffff)
// 仿真会打 "HIT BAD TRAP at PC = ..., code: ...", 从 code 就能还原出错位置
static void fail(const char *area, uintptr_t off, size_t width) {
  printf("mem-test: %s %u-bit mismatch at offset 0x%x\n",
         area, (unsigned)width, (unsigned)off);
  halt((int)((width << 24) | (off & 0xffffff)));
}

// ------------------------------ 8 位 ------------------------------
static void test_8(void) {
  volatile uint8_t *p = (volatile uint8_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t test_len = heap_len < PSRAM_TEST_SIZE ? heap_len : PSRAM_TEST_SIZE;
  size_t n = test_len / 1;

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
      fail("heap", i * 1, 8);
    }
  }
}

// ------------------------------ 16 位 ------------------------------
static void test_16(void) {
  volatile uint16_t *p = (volatile uint16_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t test_len = heap_len < PSRAM_TEST_SIZE ? heap_len : PSRAM_TEST_SIZE;
  size_t n = test_len / 2;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 2;
    p[i] = (uint16_t)(addr & 0xffff);
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 2;
    uint16_t expect = (uint16_t)(addr & 0xffff);
    if (p[i] != expect) {
      fail("heap", i * 2, 16);
    }
  }
}

// ------------------------------ 32 位 ------------------------------
static void test_32(void) {
  volatile uint32_t *p = (volatile uint32_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t test_len = heap_len < PSRAM_TEST_SIZE ? heap_len : PSRAM_TEST_SIZE;
  size_t n = test_len / 4;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 4;
    p[i] = (uint32_t)(addr & 0xffffffffu);
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 4;
    uint32_t expect = (uint32_t)(addr & 0xffffffffu);
    if (p[i] != expect) {
      fail("heap", i * 4, 32);
    }
  }
}

// ------------------------------ 64 位 ------------------------------
static void test_64(void) {
  volatile uint64_t *p = (volatile uint64_t *)heap.start;
  size_t heap_len = (size_t)((char *)heap.end - (char *)heap.start);
  size_t test_len = heap_len < PSRAM_TEST_SIZE ? heap_len : PSRAM_TEST_SIZE;
  size_t n = test_len / 8;

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 8;
    p[i] = (uint64_t)addr;                      // 地址零扩展到 64 位
  }

  for (size_t i = 0; i < n; i++) {
    uintptr_t addr = (uintptr_t)heap.start + i * 8;
    uint64_t expect = (uint64_t)addr;
    if (p[i] != expect) {
      fail("heap", i * 8, 64);
    }
  }
}

// ------------------------------ PSRAM ------------------------------
static void test_psram(void) {
  volatile uint8_t *p8 = (volatile uint8_t *)heap.start;
  volatile uint16_t *p16 = (volatile uint16_t *)heap.start;
  volatile uint32_t *p32 = (volatile uint32_t *)heap.start;
  volatile uint64_t *p64 = (volatile uint64_t *)heap.start;

  printf("  PSRAM 8-bit write/read...\n");
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 1; i++) {
    p8[i] = (uint8_t)(i ^ (i >> 3) ^ 0x5a);
  }
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 1; i++) {
    uint8_t expect = (uint8_t)(i ^ (i >> 3) ^ 0x5a);
    if (p8[i] != expect) {
      fail("PSRAM", i * 1, 8);
    }
  }

  printf("  PSRAM 16-bit write/read...\n");
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 2; i++) {
    p16[i] = (uint16_t)(i * 257u + 0x1234u);
  }
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 2; i++) {
    uint16_t expect = (uint16_t)(i * 257u + 0x1234u);
    if (p16[i] != expect) {
      fail("PSRAM", i * 2, 16);
    }
  }

  printf("  PSRAM 32-bit write/read...\n");
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 4; i++) {
    p32[i] = 0xa5a50000u ^ (uint32_t)(i * 0x01010101u);
  }
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 4; i++) {
    uint32_t expect = 0xa5a50000u ^ (uint32_t)(i * 0x01010101u);
    if (p32[i] != expect) {
      fail("PSRAM", i * 4, 32);
    }
  }

  printf("  PSRAM 64-bit write/read...\n");
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 8; i++) {
    p64[i] = 0x1234567800000000ull |
             ((uint64_t)i << 4) | (uint64_t)i;
  }
  for (size_t i = 0; i < PSRAM_TEST_SIZE / 8; i++) {
    uint64_t expect = 0x1234567800000000ull |
                      ((uint64_t)i << 4) | (uint64_t)i;
    if (p64[i] != expect) {
      fail("PSRAM", i * 8, 64);
    }
  }
}

// ------------------------------ SDRAM ------------------------------
static void test_sdram_region(const char *name, uintptr_t base, size_t len) {
  volatile uint8_t *p8 = (volatile uint8_t *)base;
  volatile uint16_t *p16 = (volatile uint16_t *)base;
  volatile uint32_t *p32 = (volatile uint32_t *)base;
  volatile uint64_t *p64 = (volatile uint64_t *)base;

  printf("  SDRAM %s 8-bit write/read at 0x%08x...\n",
         name, (unsigned)base);
  for (size_t i = 0; i < len; i++) {
    uintptr_t addr = base + i;
    p8[i] = (uint8_t)(addr ^ (addr >> 8) ^ 0xa5u);
  }
  for (size_t i = 0; i < len; i++) {
    uintptr_t addr = base + i;
    uint8_t expect = (uint8_t)(addr ^ (addr >> 8) ^ 0xa5u);
    if (p8[i] != expect)
      fail(name, i, 8);
  }

  printf("  SDRAM %s 16-bit write/read at 0x%08x...\n",
         name, (unsigned)base);
  for (size_t i = 0; i < len / 2; i++) {
    uintptr_t addr = base + i * 2;
    p16[i] = (uint16_t)(addr * 257u + (addr >> 11));
  }
  for (size_t i = 0; i < len / 2; i++) {
    uintptr_t addr = base + i * 2;
    uint16_t expect = (uint16_t)(addr * 257u + (addr >> 11));
    if (p16[i] != expect)
      fail(name, i * 2, 16);
  }

  printf("  SDRAM %s 32-bit write/read at 0x%08x...\n",
         name, (unsigned)base);
  for (size_t i = 0; i < len / 4; i++) {
    uintptr_t addr = base + i * 4;
    p32[i] = (uint32_t)addr ^ (uint32_t)(addr << 7) ^ 0x5aa5c33cu;
  }
  for (size_t i = 0; i < len / 4; i++) {
    uintptr_t addr = base + i * 4;
    uint32_t expect =
        (uint32_t)addr ^ (uint32_t)(addr << 7) ^ 0x5aa5c33cu;
    if (p32[i] != expect)
      fail(name, i * 4, 32);
  }

  printf("  SDRAM %s 64-bit write/read at 0x%08x...\n",
         name, (unsigned)base);
  for (size_t i = 0; i < len / 8; i++) {
    uintptr_t addr = base + i * 8;
    p64[i] = 0x0123456789abcdefull ^ (uint64_t)addr;
  }
  for (size_t i = 0; i < len / 8; i++) {
    uintptr_t addr = base + i * 8;
    uint64_t expect = 0x0123456789abcdefull ^ (uint64_t)addr;
    if (p64[i] != expect)
      fail(name, i * 8, 64);
  }
}

static void test_sdram_edges(void) {
  test_sdram_region("head", SDRAM_BASE, SDRAM_EDGE_TEST_SIZE);
  test_sdram_region("tail",
                    SDRAM_BASE + SDRAM_SIZE - SDRAM_EDGE_TEST_SIZE,
                    SDRAM_EDGE_TEST_SIZE);
}

// ------------------------------ main ------------------------------
int main(void) {
  printf("mem-test: testing AM heap...\n");
  test_8();
  test_16();
  test_32();
  test_64();
  printf("mem-test: AM heap PASS\n");

  printf("mem-test: testing 4 KiB PSRAM at 0x%x...\n",
         (unsigned)(uintptr_t)heap.start);
  test_psram();
  printf("mem-test: PSRAM heap PASS\n");

  printf("mem-test: testing SDRAM head and tail, 4 KiB each...\n");
  test_sdram_edges();
  printf("mem-test: SDRAM edges PASS\n");

  printf("mem-test: ALL PASS\n");
  return 0;
}
