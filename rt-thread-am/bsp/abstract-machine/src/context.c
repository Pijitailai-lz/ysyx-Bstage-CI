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
  uintptr_t stack_top = (uintptr_t)stack_addr & ~15L;
  // 这里的 Area 范围要根据你的内存布局调整，预留 4KB 足够初始 Context 存放
  Area kstack = {(void *)(stack_top - 4096), (void *)stack_top};
  return (rt_uint8_t *)kcontext(kstack, tentry, parameter);
}
