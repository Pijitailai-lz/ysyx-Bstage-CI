#include <am.h>
#include <riscv/riscv.h>
#include <klib.h>

static Context* (*user_handler)(Event, Context*) = NULL;

Context* __am_irq_handle(Context *c) {
  if (user_handler) {
    Event ev = {0};
    // 关键调试：检查地址是否重合，以及 mcause 是否正确
    printf("\n[Debug] ctx addr: %p, pdir addr: %p\n", c, &c->pdir);
    printf("[Debug] mcause: 0x%lx, mstatus: 0x%lx, mepc: 0x%lx\n", 
           (unsigned long)c->mcause, (unsigned long)c->mstatus, (unsigned long)c->mepc);
    switch (c->mcause) {
      case 11:
        ev.event = EVENT_YIELD; 
        break;
      default: 
        ev.event = EVENT_ERROR; 
        break;
    }
    c = user_handler(ev, c);
    assert(c != NULL);
  }
  return c;
}

extern void __am_asm_trap(void);

bool cte_init(Context*(*handler)(Event, Context*)) {
  // initialize exception entry
  asm volatile("csrw mtvec, %0" : : "r"(__am_asm_trap));

  // register event handler
  user_handler = handler;

  return true;
}

Context *kcontext(Area kstack, void (*entry)(void *), void *arg) {
  return NULL;
}

void yield() {
#ifdef __riscv_e
  asm volatile("li a5, -1; ecall");
#else
  asm volatile("li a7, -1; ecall");
#endif
}

bool ienabled() {
  return false;
}

void iset(bool enable) {
}
