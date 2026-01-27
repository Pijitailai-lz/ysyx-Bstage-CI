#ifndef __NPC_H__
#define __NPC_H__

#include <sys/time.h>
#include <iostream>
#include <vector>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include "Vtop.h"
#include "verilated.h"
#include <readline/readline.h>
#include <readline/history.h>

using namespace std;

// 宏定义
#define PMEM_BASE  0x80000000
#define UART_ADDR  0x10000000
#define UPTIME_LO_ADDR   0x10000018
#define UPTIME_HI_ADDR   0x1000001c

// 全局变量声明 (在 utils.cpp 中定义)
extern bool finish;
extern uint64_t boot_time_us;
extern vector<uint32_t> pmem;
extern Vtop* g_top;
extern "C" int pmem_read_dpi(int raddr);
extern "C" void pmem_write_dpi(int waddr, int wdata, unsigned char wmask);
extern "C" void itrace(int pc,int inst);

void init_disasm();
void disassemble(char *str, int size, uint64_t pc, uint8_t *code, int nbyte) ;
void reset(Vtop* top) ;
void isa_reg_display();
uint64_t get_time_us();
void load_binary(const char *filename);
void execute_once(Vtop* top);
void execute_n_times(Vtop* top, uint64_t n);
void sdb_mainloop();
void setup_simple_memory_test();

#endif