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

#include "local-include/reg.h"
#include <cpu/cpu.h>
#include <cpu/ifetch.h>
#include <cpu/decode.h>

#define R(i) gpr(i)
#define Mr vaddr_read
#define Mw vaddr_write

enum {
  TYPE_I, TYPE_U, TYPE_S,
  TYPE_N, // none
  TYPE_J, // J-type
  TYPE_R, // R-type
  TYPE_B, // B-type
};

#define src1R() do { *src1 = R(rs1); } while (0)
#define src2R() do { *src2 = R(rs2); } while (0)
#define immI() do { *imm = SEXT(BITS(i, 31, 20), 12); } while(0)
#define immU() do { *imm = ((word_t)SEXT(BITS(i, 31, 12), 20)) << 12; } while(0)
#define immS() do { \
  *imm = (SEXT(BITS(i, 31, 25), 7) << 5) | BITS(i, 11, 7); \
} while(0)
#define immJ() do { \
  *imm = (SEXT(BITS(i, 31, 31), 1) << 20) | \
         (BITS(i, 30, 21) << 1)  | \
         (BITS(i, 20, 20) << 11) | \
         (BITS(i, 19, 12) << 12); \
} while(0)
#define immB() do { \
  *imm = (SEXT(BITS(i, 31, 31), 1) << 12) | \
         (BITS(i, 7, 7) << 11) | \
         (BITS(i, 30, 25) << 5) | \
         (BITS(i, 11, 8) << 1); \
} while(0)

static void decode_operand(Decode *s, int *rd, word_t *src1, word_t *src2, word_t *imm, int type) {
  uint32_t i = s->isa.inst;
  int rs1 = BITS(i, 19, 15);
  int rs2 = BITS(i, 24, 20);
  *rd     = BITS(i, 11, 7);
  switch (type) {
    case TYPE_I: src1R();          immI(); break;
    case TYPE_U:                   immU(); break;
    case TYPE_S: src1R(); src2R(); immS(); break;
    case TYPE_N:                           break;
    case TYPE_J:                   immJ(); break;
    case TYPE_R: src1R(); src2R();         break;
    case TYPE_B: src1R(); src2R(); immB(); break;
    default: panic("unsupported type = %d", type);
  }
}

static int decode_exec(Decode *s) {
  s->dnpc = s->snpc;

#define INSTPAT_INST(s) ((s)->isa.inst)
#define INSTPAT_MATCH(s, name, type, ... /* execute body */ ) { \
  int rd = 0; \
  word_t src1 = 0, src2 = 0, imm = 0; \
  decode_operand(s, &rd, &src1, &src2, &imm, concat(TYPE_, type)); \
  __VA_ARGS__ ; \
}

INSTPAT_START();

// U-type: AUIPC
INSTPAT("???????00000?????000?????0010111", auipc , U, R(rd) = s->pc + imm);

// J-type: JAL
INSTPAT("???????00000?????000?????1101111", jal   , J, R(rd) = s->pc + 4; 
                                                      s->dnpc = s->pc + imm; 
                                                      cpu.pc = s->dnpc);

// I-type: JALR
INSTPAT("???????00000?????000?????1100111", jalr  , I, R(rd) = s->pc + 4; 
                                                      s->dnpc = (src1 + imm) & ~1ULL; 
                                                      cpu.pc = s->dnpc);

// B-type: Branches
INSTPAT("???????00000?????000?????1100011", beq   , B, if (src1 == src2) s->dnpc = s->pc + imm);
INSTPAT("???????00000?????001?????1100011", bne   , B, if (src1 != src2) s->dnpc = s->pc + imm);

// I-type: Loads
INSTPAT("???????00000?????000?????0000011", lbu   , I, R(rd) = Mr(src1 + imm, 1));
INSTPAT("???????00000?????010?????0000011", lw    , I, R(rd) = Mr(src1 + imm, 4));

// S-type: Stores
INSTPAT("???????00000?????000?????0100011", sb    , S, Mw(src1 + imm, 1, src2));
INSTPAT("???????00000?????001?????0100011", sh    , S, Mw(src1 + imm, 2, src2));
INSTPAT("???????00000?????010?????0100011", sw    , S, Mw(src1 + imm, 4, src2));

// I-type: Immediate ALU
INSTPAT("???????00000?????000?????0010011", addi  , I, R(rd) = src1 + imm);
INSTPAT("???????00000?????011?????0010011", sltiu , I, R(rd) = (uint32_t)src1 < (uint32_t)imm ? 1 : 0);
INSTPAT("???????00000?????100?????0010011", xori  , I, R(rd) = src1 ^ imm);
INSTPAT("???????00000?????111?????0010011", andi  , I, R(rd) = src1 & imm);
INSTPAT("010000000000?????101?????0010011", srai  , I, R(rd) = (int32_t)src1 >> (imm & 0x1f));

// R-type: Register ALU
INSTPAT("0000000??????????000?????0110011", add   , R, R(rd) = src1 + src2);
INSTPAT("0100000??????????000?????0110011", sub   , R, R(rd) = src1 - src2);
INSTPAT("0000000??????????001?????0110011", sll   , R, R(rd) = src1 << (src2 & 0x1f));
INSTPAT("0000000??????????011?????0110011", sltu  , R, R(rd) = (uint32_t)src1 < (uint32_t)src2 ? 1 : 0);
INSTPAT("0000000??????????100?????0110011", xor   , R, R(rd) = src1 ^ src2);
INSTPAT("0000000??????????110?????0110011", or    , R, R(rd) = src1 | src2);
INSTPAT("0000000??????????111?????0110011", and   , R, R(rd) = src1 & src2);

// SYSTEM: ebreak
INSTPAT("00000000000100000000000001110011", ebreak, N, NEMUTRAP(s->pc, R(10))); // a0 = x10

// Illegal instruction fallback
INSTPAT("????????????????????????????????", inv   , N, INV(s->pc));

INSTPAT_END();

  R(0) = 0; // x0 must always be zero

  return 0;
}

int isa_exec_once(Decode *s) {
  s->isa.inst = inst_fetch(&s->snpc, 4);
  return decode_exec(s);
}