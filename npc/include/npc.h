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
typedef struct {
    uint32_t gpr[32]; 
    uint32_t pc;
} CPU_state;

extern uint64_t total_steps;
extern bool finish;
extern uint64_t boot_time_us;
extern vector<uint32_t> pmem;
extern Vtop* g_top;
extern long img_size;
extern "C" int pmem_read_dpi(int raddr);
extern "C" void pmem_write_dpi(int waddr, int wdata, unsigned char wmask);
void reset(Vtop* top) ;

void npc_to_nemu_state(CPU_state *s);
extern void (*ref_difftest_memcpy)(uint32_t addr, void *buf, size_t n, bool direction);
extern void (*ref_difftest_regcpy)(void *dut, bool direction);
extern void (*ref_difftest_exec)(uint64_t n);
extern void (*ref_difftest_init)(int port);
void init_difftest(char *ref_so_file, long img_size);
void difftest_step();

#ifdef CONFIG_ITRACE
void itrace(Vtop* top);
void init_disasm();
void disassemble(char *str, int size, uint64_t pc, uint8_t *code, int nbyte) ;
#endif

#ifdef CONFIG_MTRACE
void mtrace(Vtop* top);
#endif

#ifdef CONFIG_FTRACE
void ftrace(uint32_t pc, uint32_t target, bool is_call,bool is_ret);
void init_ftrace(const char *elf_file) ;
void check_ftrace(Vtop* top);
#endif

void isa_reg_display();
uint64_t get_time_us();
long load_binary(const char *filename);
void execute_once(Vtop* top);
void execute_n_times(Vtop* top, uint64_t n);
void sdb_mainloop();
void setup_simple_memory_test();

#endif // __NPC_H__