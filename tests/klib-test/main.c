#include <am.h>
#include <klib.h>

// 测试框架只靠 putch 和逐字节比较，避免 klib 出错时连报错也失效。
static void log_text(const char *s) {
  while (*s) putch(*s++);
}

static bool same(const void *a, const void *b, size_t n) {
  const unsigned char *x = a, *y = b;
  for (size_t i = 0; i < n; i++) {
    if (x[i] != y[i]) return false;
  }
  return true;
}

static const char *current;

static void report(const char *status) {
  log_text(status);
  log_text(current);
  putch('\n');
}

#define TEST(fn) do { current = #fn; report("[TEST] "); } while (0)
#define PASS() report("[PASS] ")
#define CHECK(expr) do {                     \
  if (!(expr)) {                             \
    report("[FAIL] ");                       \
    log_text("  " #expr "\n");               \
    halt(1);                                 \
  }                                          \
} while (0)

static void test_memory(void) {
  // 两端保留字符，检查越界写。中间包含零字节和最高位为 1 的字节。
  char buf[] = "<abcd>";
  const char src[] = "A\0B\xff!";
  TEST(memcpy);
  CHECK(memcpy(buf + 1, src, 0) == buf + 1);
  CHECK(same(buf, "<abcd>", 7));
  CHECK(memcpy(buf + 1, src, 4) == buf + 1);
  CHECK(same(buf, "<A\0B\xff>", 7));
  PASS();

  TEST(memset);
  CHECK(memset(buf + 1, 0, 0) == buf + 1);
  CHECK(same(buf, "<A\0B\xff>", 7));
  CHECK(memset(buf + 1, 0x158, 4) == buf + 1);
  CHECK(same(buf, "<XXXX>", 7));
  CHECK(memset(buf + 2, 0, 2) == buf + 2);
  CHECK(same(buf, "<X\0\0X>", 7));
  PASS();

  TEST(memmove);
  char m[] = "12345";
  CHECK(memmove(m + 1, m, 4) == m + 1);
  CHECK(same(m, "11234", 6));
  CHECK(memmove(m, m + 1, 4) == m);
  CHECK(same(m, "12344", 6));
  CHECK(memmove(m, m, 5) == m);
  CHECK(memmove(m, m + 1, 0) == m && same(m, "12344", 6));
  PASS();

  TEST(memcmp);
  CHECK(memcmp("a", "b", 0) == 0);
  CHECK(memcmp("abX", "abY", 2) == 0);
  CHECK(memcmp("a\0b", "a\0c", 3) < 0);
  CHECK(memcmp("\xff", "\x01", 1) > 0);
  PASS();
}

static void test_strings(void) {
  TEST(strlen);
  CHECK(strlen("") == 0 && strlen("abc") == 3);
  CHECK(strlen("a\0bc") == 1);
  PASS();

  char buf[] = "<.....>";
  TEST(strcpy);
  CHECK(strcpy(buf + 1, "ab") == buf + 1);
  CHECK(same(buf, "<ab\0..>", 8));
  PASS();

  TEST(strcat);
  CHECK(strcat(buf + 1, "cd") == buf + 1);
  CHECK(same(buf, "<abcd\0>", 8));
  PASS();

  TEST(strncpy);
  CHECK(strncpy(buf + 1, "xy", 0) == buf + 1);
  CHECK(same(buf, "<abcd\0>", 8));
  CHECK(strncpy(buf + 1, "xyz", 2) == buf + 1);
  CHECK(same(buf, "<xycd\0>", 8));
  CHECK(strncpy(buf + 1, "z", 4) == buf + 1);
  CHECK(same(buf, "<z\0\0\0\0>", 8));
  PASS();

  TEST(strcmp);
  CHECK(strcmp("abc", "abc") == 0);
  CHECK(strcmp("ab", "abc") < 0);
  CHECK(strcmp("abz", "aba") > 0);
  CHECK(strcmp("\xff", "\x01") > 0);
  PASS();

  TEST(strncmp);
  CHECK(strncmp("a", "b", 0) == 0);
  CHECK(strncmp("abc", "abd", 2) == 0);
  CHECK(strncmp("abc", "abd", 3) < 0);
  CHECK(strncmp("ab", "a", 2) > 0);
  CHECK(strncmp("a\0x", "a\0y", 3) == 0);
  PASS();
}

static void test_stdlib(void) {
  TEST(abs);
  CHECK(abs(-42) == 42 && abs(0) == 0 && abs(42) == 42);
  PASS();

  TEST(atoi);
  CHECK(atoi("  123x") == 123 && atoi("007") == 7 && atoi("") == 0);
  PASS();

  TEST(srand/rand);
  srand(1);
  CHECK(rand() == 16838 && rand() == 5758);
  srand(1);
  CHECK(rand() == 16838);
  PASS();

  TEST(malloc);
  CHECK(malloc(0) == NULL);
  unsigned char *a = malloc(9);
  unsigned char *b = malloc(3);
  CHECK(a && b && (uintptr_t)b >= (uintptr_t)a + 9);
  CHECK(((uintptr_t)b & 7) == 0);
  a[8] = 42;
  b[0] = 7;
  CHECK(a[8] == 42 && b[0] == 7);
  PASS();

  TEST(free);
  free(a);
  free(b);
  PASS();
}

// 链接器将 putch 调用转到这里，仅在 printf 用例中记录字符。
void __real_putch(char ch);
static bool capture;
static char output[32];
static size_t count;

void __wrap_putch(char ch) {
  if (!capture) {
    __real_putch(ch);
    return;
  }
  if (count < sizeof(output)) output[count] = ch;
  count++;
}

static void test_stdio(void) {
  char buf[64];
  TEST(sprintf);
  CHECK(sprintf(buf, "%s %c %% %05d %08x", "ok", 'A', -42, 0xabu) == 21);
  CHECK(same(buf, "ok A % -0042 000000ab", 22));
  CHECK(sprintf(buf, "%u %d %lld", 0xffffffffu, 0, -4294967296LL) == 24);
  CHECK(same(buf, "4294967295 0 -4294967296", 25));
  PASS();

  TEST(snprintf);
  char small[] = "<....>";
  CHECK(snprintf(small + 1, 0, "abc") == 3 && same(small, "<....>", 7));
  CHECK(snprintf(small + 1, 1, "abc") == 3 && same(small, "<\0...>", 7));
  CHECK(snprintf(small + 1, 4, "abcde") == 5 && same(small, "<abc\0>", 7));
  PASS();

  TEST(printf);
  capture = true;
  int n = printf("%s %d %x", "ok", -7, 42u);
  capture = false;
  CHECK(n == 8 && count == 8 && same(output, "ok -7 2a", 8));
  PASS();
}

int main(const char *args) {
  log_text("===== KLIB TEST =====\n");
  test_memory();
  test_strings();
  test_stdlib();
  test_stdio();
  log_text("KLIB TEST PASS\n");
  return 0;
}
