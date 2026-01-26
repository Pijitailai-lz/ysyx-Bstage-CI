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

bool isa_difftest_checkregs(CPU_state *ref_r, vaddr_t pc) {
  // 1. 遍历并对比 32 个通用寄存器
  for (int i = 0; i < 32; i++) {
    if (ref_r->gpr[i] != cpu.gpr[i]) {
      printf("Mismatch at PC = 0x%08x: \n", pc);
      printf("  GPR[%d]: REF = 0x%08x, DUT = 0x%08x\n", 
              i, ref_r->gpr[i], cpu.gpr[i]);
      return false;
    }
  }

  // 2. 对比 PC
  // 注意：REF 的 PC 应该和当前指令的 PC 对应
  if (ref_r->pc != cpu.pc) {
    printf("Mismatch: PC expected 0x%08x, but DUT is at 0x%08x\n", ref_r->pc, cpu.pc);
    return false;
  }

  return true;
}

void isa_difftest_attach() {
}
