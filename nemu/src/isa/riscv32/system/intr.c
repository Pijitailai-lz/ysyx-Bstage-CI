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

word_t isa_raise_intr(word_t NO, vaddr_t epc) {
  /* TODO: Trigger an interrupt/exception with ``NO''.
   * Then return the address of the interrupt/exception vector.
   */

  cpu.csr.mepc = epc;

  // 2. 设置异常原因 (Environment call 是 11，当然这里由参数 NO 传入)
  cpu.csr.mcause = NO;

  // 3. 此时 mstatus 可能需要更新（比如为了支持中断嵌套，需要把 MIE 存入 MPIE）
  // 但 PA 文档说了暂时可以把它当普通寄存器，所以暂时不改也行，或者清零。

  // 4. 返回 mtvec 中保存的异常入口地址
  // 硬件之后会自动把这个返回值赋给 dnpc (或者是你手动在执行 ecall 时赋值)
  return cpu.csr.mtvec;
}

word_t isa_query_intr() {
  return INTR_EMPTY;
}
