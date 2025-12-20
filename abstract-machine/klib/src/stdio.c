#include <am.h>
#include <klib.h>
#include <klib-macros.h>
#include <stdarg.h>

#if !defined(__ISA_NATIVE__) || defined(__NATIVE_USE_KLIB__)

int printf(const char *fmt, ...) {
  panic("Not implemented");
}

int vsprintf(char *out, const char *fmt, va_list ap) {
  char *p = out;
  while (*fmt) {
    if (*fmt != '%') {
      *p++ = *fmt++;
      continue;
    }
    fmt++; // skip '%'

    if (*fmt == 's') {
      char *s = va_arg(ap, char *);
      if (s == NULL) s = "(null)";
      while (*s) {
        *p++ = *s++;
      }
      fmt++;
    } else if (*fmt == 'd') {
      int n = va_arg(ap, int);
      
      if (n == 0) {
        *p++ = '0';
      } else {
        char buf[12]; // "-2147483648" needs 11 chars + '\0'
        int i = 0;
        int neg = 0;
        unsigned int un;

        if (n < 0) {
          neg = 1;
          // Safe absolute value using unsigned arithmetic to avoid INT_MIN overflow
          un = (unsigned int)(-(unsigned int)n);
        } else {
          un = (unsigned int)n;
        }

        while (un > 0) {
          buf[i++] = '0' + (un % 10);
          un /= 10;
        }
        if (neg) {
          buf[i++] = '-';
        }

        // Write in reverse order
        while (i > 0) {
          *p++ = buf[--i];
        }
      }
      fmt++;
    } else if (*fmt == '%') {
      *p++ = '%';
      fmt++;
    } else {
      // Unknown format: output as-is
      *p++ = '%';
      *p++ = *fmt;
      fmt++;
    }
  }
  *p = '\0';
  return p - out;
}

int sprintf(char *out, const char *fmt, ...) {
  va_list ap;
  va_start(ap, fmt);
  int ret = vsprintf(out, fmt, ap);
  va_end(ap);
  return ret;
}

int snprintf(char *out, size_t n, const char *fmt, ...) {
  panic("Not implemented");
}

int vsnprintf(char *out, size_t n, const char *fmt, va_list ap) {
  panic("Not implemented");
}

#endif