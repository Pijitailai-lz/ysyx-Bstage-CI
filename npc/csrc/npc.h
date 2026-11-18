#ifndef __NPC_H__
#define __NPC_H__

#include <sys/time.h>
#include <iostream>
#include <vector>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include "Vysyx_25110284.h"
#include "verilated.h"
#ifdef CONFIG_FST_WAVE
#include "verilated_fst_c.h"
#endif
#include <readline/readline.h>
#include <readline/history.h>
#include <stdlib.h>
#include <string.h>
#include <SDL2/SDL.h>

using namespace std;

// 宏定义
#define PMEM_BASE 0x80000000
#define UART_ADDR 0x10000000
#define UPTIME_LO_ADDR 0x10000018
#define UPTIME_HI_ADDR 0x1000001c
#define VGACTL_ADDR 0x10000100
#define FB_ADDR   0xa1000000
#define SCREEN_W  400
#define SCREEN_H  300
#define KBD_ADDR  0xa0000060
#define KEYDOWN_MASK 0x8000
#define MAP(c, f) c(f)
typedef struct {
    uint32_t gpr[32]; 
    uint32_t pc;
    uint32_t mstatus;
    uint32_t mtvec;
    uint32_t mepc;
    uint32_t mcause;
} CPU_state;

enum { NPC_RUNNING, NPC_STOP, NPC_END, NPC_ABORT };
typedef struct {
  int state;
  uint32_t halt_pc;
  uint32_t halt_ret;
} NPCState;

typedef struct {
    uint64_t ifu_fetch;
    uint64_t ifu_no_fetch;
    uint64_t icache_hit;
    uint64_t icache_miss;
    uint64_t icache_bypass;
    uint64_t ifu_ar_wait_cycles;
    uint64_t ifu_r_wait_cycles;
    uint64_t ifu_ar_fire_cycles;
    uint64_t ifu_lsu_block_cycles;
    uint64_t icache_lookup_cycles;
    uint64_t icache_hit_resp_cycles;
    uint64_t icache_fill_resp_cycles;
    uint64_t icache_bypass_resp_cycles;
    uint64_t ifu_other_cycles;
    uint64_t committed;
    uint64_t lsu_load_data;
    uint64_t lsu_store_done;
    uint64_t lsu_load_latency;
    uint64_t lsu_store_latency;
    uint64_t compute;
    uint64_t load;
    uint64_t store;
    uint64_t branch;
    uint64_t jump;
    uint64_t csr;
    uint64_t system;
    uint64_t illegal;
    uint64_t category_cycles[8];
} StatisticsData;

void key_enqueue();
void device_update();
void sdl_clear_event_queue();
void init_device();
void init_vga();
void update_screen();
void vga_update_screen();
void init_i8042();
void send_key(uint8_t scancode, bool is_keydown);
uint32_t key_dequeue();

void init_keymap() ;
extern uint32_t *vga_vmem ;
extern uint32_t vga_ctl[2];     
extern SDL_Renderer *renderer;
extern SDL_Texture *texture ;
extern uint32_t i8042_data_port_base;

extern NPCState npc_state;
extern bool is_skip_difftest;
extern uint64_t boot_time_us;
extern uint64_t total_exec_cycles;
extern vector<uint32_t> pmem;
extern Vysyx_25110284* g_top;
extern StatisticsData statistics_data;
#ifdef CONFIG_FST_WAVE
extern VerilatedFstC* tfp;
extern uint64_t sim_time;
#endif
extern long img_size;
extern "C" int pmem_read_dpi(int raddr);
extern "C" void pmem_write_dpi(int waddr, int wdata, unsigned char wmask);
void reset(Vysyx_25110284* top) ;
void notify_illegal_inst(Vysyx_25110284* top);

void npc_to_nemu_state(CPU_state *s);
extern void (*ref_difftest_memcpy)(uint32_t addr, void *buf, size_t n, bool direction);
extern void (*ref_difftest_regcpy)(void *dut, bool direction);
extern void (*ref_difftest_exec)(uint64_t n);
extern void (*ref_difftest_init)(int port);
extern uint32_t commit_pc;
void init_difftest(char *ref_so_file, long img_size);
void difftest();
void difftest_skip_ref();

void itrace(Vysyx_25110284* top);
void init_disasm();
void disassemble(char *str, int size, uint64_t pc, uint8_t *code, int nbyte) ;

void mtrace(Vysyx_25110284* top);

void check_ftrace(uint32_t pc, uint32_t target, bool is_call,bool is_ret);
void init_ftrace(const char *elf_file) ;
void ftrace(Vysyx_25110284* top);

void isa_reg_display();
uint64_t get_time_us();
long load_binary(const char *filename);
void execute_once(Vysyx_25110284* top);
void execute_n_times(Vysyx_25110284* top, uint64_t n);
#ifdef CONFIG_STATISTICS
void statistics_sample(Vysyx_25110284* top);
void statistics();
#endif
void sdb_mainloop();

#endif // __NPC_H__
