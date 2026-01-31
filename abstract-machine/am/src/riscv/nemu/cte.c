#include <am.h>
#include <riscv/riscv.h>
#include <klib.h>

static Context* (*user_handler)(Event, Context*) = NULL;

Context* __am_irq_handle(Context *c) {
  if (user_handler) {
    Event ev = {0};
    // 在 abstract-machine/am/src/riscv/nemu/cte.c 中
printf("[Debug] ctx: %p, pdir: %p\n", c, &c->pdir);
printf("[Debug] cause: %x, status: %x, epc: %x\n", (unsigned int)c->mcause, (unsigned int)c->mstatus, (unsigned int)c->mepc);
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
