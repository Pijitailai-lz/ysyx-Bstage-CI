#include <am.h>
#include <klib.h>
#include <klib-macros.h>
#include <stdarg.h>
#include <limits.h>

#if !defined(__ISA_NATIVE__) || defined(__NATIVE_USE_KLIB__)

/* 输出一个字符：
 * - out != NULL: 写入字符串
 * - out == NULL: 调用 putch 输出到串口
 */
static void put_char(char **out, char c, size_t *cnt, size_t limit) {
  if (out) {
    if (*cnt + 1 < limit) {
      **out = c;
      (*out)++;
    }
  } else {
    putch(c);
  }
  (*cnt)++;
}

/* 打印无符号整数（base = 10 / 16） */
static void print_uint(char **out, uint32_t val, int base,
                       size_t *cnt, size_t limit) {
  char buf[32];
  int i = 0;

  if (val == 0) {
    put_char(out, '0', cnt, limit);
    return;
  }

  while (val) {
    int d = val % base;
    buf[i++] = (d < 10) ? ('0' + d) : ('a' + d - 10);
    val /= base;
  }

  while (i--) {
    put_char(out, buf[i], cnt, limit);
  }
}

/* 打印有符号整数（修复 INT32_MIN 溢出问题） */
static void print_int(char **out, int32_t val,
                      size_t *cnt, size_t limit) {
  if (val < 0) {
    put_char(out, '-', cnt, limit);

    /* 使用 uint32_t 避免 INT32_MIN 溢出 */
    uint32_t u = (uint32_t)(-(int64_t)val);
    print_uint(out, u, 10, cnt, limit);
  } else {
    print_uint(out, (uint32_t)val, 10, cnt, limit);
  }
}

int vsnprintf(char *out, size_t n, const char *fmt, va_list ap) {
  size_t cnt = 0;
  char *ptr = out;

  for (; *fmt; fmt++) {
    if (*fmt != '%') {
      put_char(out ? &ptr : NULL, *fmt, &cnt, n);
      continue;
    }

    fmt++;  // skip '%'
    switch (*fmt) {
      case 'c': {
        char c = (char)va_arg(ap, int);
        put_char(out ? &ptr : NULL, c, &cnt, n);
        break;
      }
      case 's': {
        const char *s = va_arg(ap, const char *);
        if (!s) s = "(null)";
        while (*s) {
          put_char(out ? &ptr : NULL, *s++, &cnt, n);
        }
        break;
      }
      case 'd': {
        int v = va_arg(ap, int);
        print_int(out ? &ptr : NULL, v, &cnt, n);
        break;
      }
      case 'u': {
        uint32_t v = va_arg(ap, uint32_t);
        print_uint(out ? &ptr : NULL, v, 10, &cnt, n);
        break;
      }
      case 'x': {
        uint32_t v = va_arg(ap, uint32_t);
        print_uint(out ? &ptr : NULL, v, 16, &cnt, n);
        break;
      }
      case '%': {
        put_char(out ? &ptr : NULL, '%', &cnt, n);
        break;
      }
      default:
        /* 未知格式符，按字面输出 */
        put_char(out ? &ptr : NULL, '%', &cnt, n);
        put_char(out ? &ptr : NULL, *fmt, &cnt, n);
        break;
    }
  }

  /* 保证字符串以 '\0' 结尾 */
  if (out && n > 0) {
    if (cnt < n) *ptr = '\0';
    else out[n - 1] = '\0';
  }

  return cnt;
}

int vsprintf(char *out, const char *fmt, va_list ap) {
  return vsnprintf(out, (size_t)-1, fmt, ap);
}

int sprintf(char *out, const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  int ret = vsnprintf(out, (size_t)-1, fmt, ap);
  va_end(ap);
  return ret;
}

int snprintf(char *out, size_t n, const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  int ret = vsnprintf(out, n, fmt, ap);
  va_end(ap);
  return ret;
}

int printf(const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  int ret = vsnprintf(NULL, 0, fmt, ap);
  va_end(ap);
  return ret;
}

#endif
