#include <am.h>
#include <klib.h>
#include <rtthread.h>

// 1. 全局变量，用于在 ev_handler 中进行上下文切换逻辑
static rt_ubase_t *rt_from;
static rt_ubase_t  rt_to;

/* --- 2. CTE 事件处理回调 --- */
static Context* ev_handler(Event e, Context *c) {
  // 识别主动 yield 或 硬件时钟中断
  if (e.event == EVENT_YIELD || e.event == EVENT_IRQ_TIMER) {
    if (rt_from) {
      *rt_from = (rt_ubase_t)c; // 保存当前任务的上下文
      rt_from = NULL;           // 复位，防止重复保存
    }
    if (rt_to) {
      c = (Context *)rt_to;     // 切换到目标任务的上下文
    }
  }
  return c;
}

/* --- 3. RT-Thread 硬件抽象层接口实现 --- */

void __am_cte_init() {
  cte_init(ev_handler);
}

// 任务主动切换
void rt_hw_context_switch(rt_ubase_t from, rt_ubase_t to) {
  rt_from = (rt_ubase_t *)from;
  rt_to = to;
  yield();
}

// 启动第一个任务
void rt_hw_context_switch_to(rt_ubase_t to) {
  rt_from = NULL;
  rt_to = to;
  yield();
}

// 中断中触发的切换（解决之前的 undefined reference 报错）
void rt_hw_context_switch_interrupt(void *context, rt_ubase_t from, rt_ubase_t to, struct rt_thread *to_thread) {
  rt_from = (rt_ubase_t *)from;
  rt_to = to;
  // 中断里不需要 yield，因为已经在 trap 流程中了
}

// 栈初始化
rt_uint8_t *rt_hw_stack_init(void *tentry, void *parameter, rt_uint8_t *stack_addr, void *texit) {
  // 1. 严格对齐栈顶
  uintptr_t stack_top = (uintptr_t)stack_addr & ~15L;

  // 2. 关键：kcontext 会把结构体放在 Area.end 的下方
  // 我们给它一个很小的空间（比如 512 字节），确保结构体紧贴着 stack_top
  Area kstack = {(void *)(stack_top - 512), (void *)stack_top};

  // 3. 调用 AM 的接口，它会在 (void*)stack_top - sizeof(Context) 处构造上下文
  Context *c = kcontext(kstack, tentry, parameter);

  // 4. RT-Thread 预期返回的是【当前栈指针】。
  // 在 AM 中，c 刚好就是这个指向构造好的 Context 的指针。
  return (rt_uint8_t *)c;
}
