#include <am.h>
#include <klib.h>
#include <klib-macros.h>
#include <stdarg.h>
#include <limits.h>

#if !defined(__ISA_NATIVE__) || defined(__NATIVE_USE_KLIB__)

// 输出一个字符： out != NULL: 写入字符串   out == NULL: 调用 putch 输出到串口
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

// 先算出数字长度，再按字段宽度补空格或 0；负号计入宽度。
static void print_uint(char **out, uint64_t val, int base,
                       int width, char pad, bool negative,
                       size_t *cnt, size_t limit) {
  char buf[32];
  int i = 0;

  do {
    int d = val % base;
    buf[i++] = (d < 10) ? ('0' + d) : ('a' + d - 10);
    val /= base;
  } while (val);

  int padding = width - i - (negative ? 1 : 0);
  if (pad == ' ') {
    while (padding-- > 0) put_char(out, ' ', cnt, limit);
  }
  if (negative) put_char(out, '-', cnt, limit);
  if (pad == '0') {
    while (padding-- > 0) put_char(out, '0', cnt, limit);
  }

  while (i--) {
    put_char(out, buf[i], cnt, limit);
  }
}

// 打印有符号整数
static void print_int(char **out, int64_t val, int width, char pad,
                      size_t *cnt, size_t limit) {
  // 用无符号运算取绝对值，INT64_MIN 也不会发生有符号溢出。
  uint64_t magnitude = val < 0 ? 0 - (uint64_t)val : (uint64_t)val;
  print_uint(out, magnitude, 10, width, pad, val < 0, cnt, limit);
}

typedef enum {
  LEN_NONE,
  LEN_HH,
  LEN_H,
  LEN_L,
  LEN_LL,
  LEN_Z,
} length_modifier_t;

static int64_t read_signed(va_list *ap, length_modifier_t len) {
  switch (len) {
    case LEN_HH: return (int8_t)va_arg(*ap, int);
    case LEN_H:  return (int16_t)va_arg(*ap, int);
    case LEN_L:  return (int64_t)va_arg(*ap, long);
    case LEN_LL: return (int64_t)va_arg(*ap, long long);
    case LEN_Z:  return (int64_t)va_arg(*ap, ptrdiff_t);
    case LEN_NONE:
    default:     return (int64_t)va_arg(*ap, int);
  }
}

static uint64_t read_unsigned(va_list *ap, length_modifier_t len) {
  switch (len) {
    case LEN_HH: return (uint8_t)va_arg(*ap, unsigned int);
    case LEN_H:  return (uint16_t)va_arg(*ap, unsigned int);
    case LEN_L:  return (uint64_t)va_arg(*ap, unsigned long);
    case LEN_LL: return (uint64_t)va_arg(*ap, unsigned long long);
    case LEN_Z:  return (uint64_t)va_arg(*ap, size_t);
    case LEN_NONE:
    default:     return (uint64_t)va_arg(*ap, unsigned int);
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

    const char *spec_start = fmt;
    fmt++;
    char pad = ' ';
    int width = 0;
    if (*fmt == '0') {
      pad = '0';
      fmt++;
    }
    while (*fmt >= '0' && *fmt <= '9') {
      int digit = *fmt - '0';
      if (width > (INT_MAX - digit) / 10) width = INT_MAX;
      else width = width * 10 + digit;
      fmt++;
    }

    length_modifier_t len = LEN_NONE;
    if (*fmt == 'h') {
      fmt++;
      if (*fmt == 'h') {
        len = LEN_HH;
        fmt++;
      } else {
        len = LEN_H;
      }
    } else if (*fmt == 'l') {
      fmt++;
      if (*fmt == 'l') {
        len = LEN_LL;
        fmt++;
      } else {
        len = LEN_L;
      }
    } else if (*fmt == 'z') {
      len = LEN_Z;
      fmt++;
    }

    // 不完整的格式到这里结束，避免越过字符串末尾。
    if (*fmt == '\0') {
      while (spec_start < fmt) put_char(out ? &ptr : NULL, *spec_start++, &cnt, n);
      break;
    }
    switch (*fmt) {
      case 'c': {
        char c = (char)va_arg(ap, int);
        for (int i = 1; i < width; i++) put_char(out ? &ptr : NULL, ' ', &cnt, n);
        put_char(out ? &ptr : NULL, c, &cnt, n);
        break;
      }
      case 's': {
        const char *s = va_arg(ap, const char *);
        if (!s) s = "(null)";
        size_t len = strlen(s);
        for (size_t i = len; i < (size_t)width; i++)
          put_char(out ? &ptr : NULL, ' ', &cnt, n);
        while (*s) {
          put_char(out ? &ptr : NULL, *s++, &cnt, n);
        }
        break;
      }
      case 'd': {
        int64_t v = read_signed(&ap, len);
        print_int(out ? &ptr : NULL, v, width, pad, &cnt, n);
        break;
      }
      case 'u': {
        uint64_t v = read_unsigned(&ap, len);
        print_uint(out ? &ptr : NULL, v, 10, width, pad, false, &cnt, n);
        break;
      }
      case 'x': {
        uint64_t v = read_unsigned(&ap, len);
        print_uint(out ? &ptr : NULL, v, 16, width, pad, false, &cnt, n);
        break;
      }
      case '%': {
        put_char(out ? &ptr : NULL, '%', &cnt, n);
        break;
      }
      default:
        // 暂不支持的格式仍原样输出。
        while (spec_start <= fmt)
          put_char(out ? &ptr : NULL, *spec_start++, &cnt, n);
        break;
    }
  }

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
