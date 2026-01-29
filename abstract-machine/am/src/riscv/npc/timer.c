#include <am.h>
void __am_timer_init() {
}//

static inline uint32_t inl(uintptr_t addr) {
  return *(volatile uint32_t *)addr;
}

void __am_timer_uptime(AM_TIMER_UPTIME_T *uptime) {
  uint32_t lo = inl(0x10000018);
  uint32_t hi = inl(0x1000001c);
  uptime->us = ((uint64_t)hi << 32) | lo;
}


void __am_timer_rtc(AM_TIMER_RTC_T *rtc) {

  rtc->second = 0;
  rtc->minute = 0;
  rtc->hour   = 0;
  rtc->day    = 0;
  rtc->month  = 0;
  rtc->year   = 2026;
}//
