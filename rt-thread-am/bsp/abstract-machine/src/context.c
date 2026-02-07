#include <am.h>
#include <klib.h>
#include <rtthread.h>

typedef struct {
  rt_ubase_t *from;
  rt_ubase_t *to;
} SwitchInfo;

typedef struct {
  void (*tentry)(void *);
  void *parameter;
  void (*texit)(void);
} StackFrame;


static void thread_entry_wrapper(void *arg) {
  StackFrame *frame = (StackFrame *)arg;
  frame->tentry(frame->parameter);
  if (frame->texit) frame->texit();
  while (1); 
}


static Context* ev_handler(Event e, Context *c) {
  switch (e.event) {
    case EVENT_YIELD: {
      rt_thread_t cur = rt_thread_self();
      SwitchInfo *info = (SwitchInfo *)(uintptr_t)cur->user_data;
      if (info) {
        if (info->from) *(info->from) = (rt_ubase_t)c;
        c = (Context *)(*(info->to));
      }
      break;
    }
    case EVENT_IRQ_TIMER:
      break;
    default: 
      printf("Unhandled event ID = %d\n", e.event); 
      assert(0);
  }
  return c;
}

void __am_cte_init() {
  cte_init(ev_handler);
}

void rt_hw_context_switch(rt_ubase_t from, rt_ubase_t to) {
  rt_thread_t cur = rt_thread_self();
  rt_ubase_t old_user_data = cur->user_data; 

  SwitchInfo info = {(rt_ubase_t *)from, (rt_ubase_t *)to};
  cur->user_data = (rt_ubase_t)&info; 

  yield(); 

  cur->user_data = old_user_data;
}

void rt_hw_context_switch_to(rt_ubase_t to) {
  rt_thread_t cur = rt_thread_self();
  SwitchInfo info = {NULL, (rt_ubase_t *)to};
  cur->user_data = (rt_ubase_t)&info;

  yield();
}

void rt_hw_context_switch_interrupt(void *context, rt_ubase_t from, rt_ubase_t to, struct rt_thread *to_thread) {
  assert(0);
}

rt_uint8_t *rt_hw_stack_init(void *tentry, void *parameter, rt_uint8_t *stack_addr, void *texit) {
  uintptr_t stack_top = (uintptr_t)stack_addr;
  stack_top &= ~15L;

  stack_top -= sizeof(StackFrame);
  StackFrame *frame = (StackFrame *)stack_top;

  frame->tentry = (void (*)(void *))tentry;
  frame->parameter = parameter;
  frame->texit = (void (*)(void))texit;

  Area kstack = {(void *)(stack_top - 4096), (void *)stack_top}; 
  Context *c = kcontext(kstack, thread_entry_wrapper, frame);

  return (rt_uint8_t *)c;
}
