#ifndef ARCH_H__
#define ARCH_H__

#ifdef __riscv_e
#define NR_REGS 16
#else
#define NR_REGS 32
#endif

struct Context {
  // TODO: fix the order of these members to match trap.S
 void *pdir; 
  
  // 接下来是 x1 ~ x31
  // 注意：因为 pdir 已经占了 4 字节，所以这里的数组长度要减 1
  uintptr_t gpr[NR_REGS - 1]; 

  // 这里的顺序必须严格匹配 trap.S 中 OFFSET_CAUSE/STATUS/EPC 的顺序
  uintptr_t mcause;
  uintptr_t mstatus;
  uintptr_t mepc;
};

#ifdef __riscv_e
#define GPR1 gpr[15] // a5
#else
#define GPR1 gpr[17] // a7
#endif

#define GPR2 gpr[0]
#define GPR3 gpr[0]
#define GPR4 gpr[0]
#define GPRx gpr[0]

#endif
