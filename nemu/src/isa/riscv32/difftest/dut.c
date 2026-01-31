/***************************************************************************************
* Copyright (c) 2014-2024 Zihao Yu, Nanjing University
*
* NEMU is licensed under Mulan PSL v2.
* You can use this software according to the terms and conditions of the Mulan PSL v2.
* You may obtain a copy of Mulan PSL v2 at:
*          http://license.coscl.org.cn/MulanPSL2
*
* THIS SOFTWARE IS PROVIDED ON AN "AS IS" BASIS, WITHOUT WARRANTIES OF ANY KIND,
* EITHER EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO NON-INFRINGEMENT,
* MERCHANTABILITY OR FIT FOR A PARTICULAR PURPOSE.
*
* See the Mulan PSL v2 for more details.
***************************************************************************************/

#include <isa.h>
#include <cpu/difftest.h>
#include "../local-include/reg.h"

bool isa_difftest_checkregs(CPU_state *ref_r, vaddr_t pc) {//
  for (int i = 0; i < 32; i++) {
    if (ref_r->gpr[i] != cpu.gpr[i]) {
      // 使用 ANSI_FG_RED 宏，并确保在结尾使用 ANSI_NONE 重置颜色
      printf(ANSI_FG_RED "[DiffTest] Check failed at Instruction PC = 0x%08x" ANSI_NONE "\n", pc); 
      printf("Register " ANSI_FG_YELLOW "%s" ANSI_NONE " mismatch!\n", reg_name(i));
      printf("  REF expect 0x%08x, DUT got " ANSI_FG_RED "0x%08x" ANSI_NONE "\n", ref_r->gpr[i], cpu.gpr[i]);
      return false;
    }
  }

  if (ref_r->pc != cpu.pc) {
    printf(ANSI_FG_RED "[DiffTest] PC Mismatch after executing instruction at 0x%08x" ANSI_NONE "\n", pc);
    printf("  Next PC: REF expect 0x%08x, DUT got " ANSI_FG_RED "0x%08x" ANSI_NONE "\n", ref_r->pc, cpu.pc);
    return false;
  }

  if (ref_r->csr.mstatus != cpu.csr.mstatus) {
    printf(ANSI_FG_RED "[DiffTest] CSR mstatus Mismatch! REF: 0x%08x, DUT: 0x%08x\n" ANSI_NONE, ref_r->csr.mstatus, cpu.csr.mstatus);
    return false;
  }
  if (ref_r->csr.mtvec != cpu.csr.mtvec) {
    printf(ANSI_FG_RED "[DiffTest] CSR mtvec Mismatch! REF: 0x%08x, DUT: 0x%08x\n" ANSI_NONE, ref_r->csr.mtvec, cpu.csr.mtvec);
    return false;
  }
  if (ref_r->csr.mepc != cpu.csr.mepc) {
    printf(ANSI_FG_RED "[DiffTest] CSR mepc Mismatch! REF: 0x%08x, DUT: 0x%08x\n" ANSI_NONE, ref_r->csr.mepc, cpu.csr.mepc);
    return false;
  }
  if (ref_r->csr.mcause != cpu.csr.mcause) {
    printf(ANSI_FG_RED "[DiffTest] CSR mcause Mismatch! REF: 0x%08x, DUT: 0x%08x\n" ANSI_NONE, ref_r->csr.mcause, cpu.csr.mcause);
    return false;
  }
  
  return true;
}//

void isa_difftest_attach() {
}
