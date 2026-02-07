#include <am.h>
#include <klib.h>
#include <rtthread.h>

/* --- 1. 数据结构定义 (必须放在最前面) --- */

// 用于传递切换信息的结构体
typedef struct {
  rt_ubase_t *from;
  rt_ubase_t *to;
} SwitchInfo;

// 用于在栈上存放启动参数
typedef struct {
  void (*tentry)(void *);
  void *parameter;
  void (*texit)(void);
} StackFrame;

/* --- 2. 内部辅助函数 --- */

// 包裹函数：符合 kcontext 的签名要求
static void thread_entry_wrapper(void *arg) {
  StackFrame *frame = (StackFrame *)arg;
  frame->tentry(frame->parameter);
  if (frame->texit) frame->texit();
  while (1); 
}

/* --- 3. CTE 事件处理回调 --- */

static Context* ev_handler(Event e, Context *c) {
  switch (e.event) {
    case EVENT_YIELD: {
      rt_thread_t cur = rt_thread_self();
      // 将 user_data 转回结构体指针 (先转为 uintptr_t 避免警告)
      SwitchInfo *info = (SwitchInfo *)(uintptr_t)cur->user_data;
      if (info) {
        if (info->from) *(info->from) = (rt_ubase_t)c;
        c = (Context *)(*(info->to));
      }
      break;
    }
    case EVENT_IRQ_TIMER:
      // native 平台下识别时钟中断，直接返回当前上下文
      break;
    default: 
      printf("Unhandled event ID = %d\n", e.event); 
      assert(0);
  }
  return c;
}

/* --- 4. RT-Thread 硬件抽象层接口实现 --- */

void __am_cte_init() {
  cte_init(ev_handler);
}

void rt_hw_context_switch(rt_ubase_t from, rt_ubase_t to) {
  rt_thread_t cur = rt_thread_self();
  rt_ubase_t old_user_data = cur->user_data; 

  // 将切换信息打包，存入当前线程的 PCB
  SwitchInfo info = {(rt_ubase_t *)from, (rt_ubase_t *)to};
  cur->user_data = (rt_ubase_t)&info; 

  yield(); 

  // 切换回来后恢复原有的 user_data
  cur->user_data = old_user_data;
}

void rt_hw_context_switch_to(rt_ubase_t to) {
  rt_thread_t cur = rt_thread_self();
  // 注意：SwitchInfo 必须在 yield 触发期间有效
  // 这里使用局部变量 info 是安全的，因为 yield 会挂起当前线程，其栈帧保持不变
  SwitchInfo info = {NULL, (rt_ubase_t *)to};
  cur->user_data = (rt_ubase_t)&info;

  yield();
}

void rt_hw_context_switch_interrupt(void *context, rt_ubase_t from, rt_ubase_t to, struct rt_thread *to_thread) {
  assert(0);
}

rt_uint8_t *rt_hw_stack_init(void *tentry, void *parameter, rt_uint8_t *stack_addr, void *texit) {
  // 1. 对齐栈地址 (向下对齐到 16 字节以符合 RISC-V 规范)
  uintptr_t stack_top = (uintptr_t)stack_addr;
  stack_top &= ~15L;

  // 2. 在栈顶预留参数空间
  stack_top -= sizeof(StackFrame);
  StackFrame *frame = (StackFrame *)stack_top;

  frame->tentry = (void (*)(void *))tentry;
  frame->parameter = parameter;
  frame->texit = (void (*)(void))texit;

  // 3. 准备 kcontext 区域
  // 此时 stack_top 指向参数，Context 应该存放在其下方
  // 预留足够的空间（如 4KB）给 Context 使用
  Area kstack = {(void *)(stack_top - 4096), (void *)stack_top}; 
  Context *c = kcontext(kstack, thread_entry_wrapper, frame);

  return (rt_uint8_t *)c;
}
