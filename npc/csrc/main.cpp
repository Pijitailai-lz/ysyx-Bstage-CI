#include <sys/time.h>
#include <iostream>
#include <vector>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include "Vtop.h"              // 由 Verilator 生成的顶层模块头文件
#include "verilated.h"         // Verilator 运行时库
//#include "verilated_vcd_c.h"   // VCD 波形文件支持

using namespace std;

#define PMEM_BASE  0x80000000
#define UART_ADDR  0x10000000
#define UPTIME_LO_ADDR   0x10000018
#define UPTIME_HI_ADDR   0x1000001c

// 全局变量:用于控制仿真结束
static bool finish = false;

static uint64_t boot_time_us = 0;

vector<uint32_t> pmem(102400000, 0);


static uint64_t get_time_us() {
    struct timeval tv;
    gettimeofday(&tv, NULL);
    return tv.tv_sec * 1000000ULL + tv.tv_usec;
}

void load_binary(const char *filename) {
    FILE *file = fopen(filename, "rb");
    if (!file) {
        cerr << "Error: Cannot open file " << filename << endl;
        exit(1);
    }
    size_t words_read = fread(pmem.data(), sizeof(uint32_t), pmem.size(), file);
    cout << "\033[1;34mLoaded " << words_read << " words from " << filename << " into memory\033[0m" << endl;
    fclose(file);
}

extern "C" void notify_ebreak(int ebreak_code) {
     if (ebreak_code == 0) {
        cout << "\033[1;32mHIT GOOD TRAP\033[0m" << endl;
    } else {
        cout << "\033[1;31mHIT BAD TRAP\033[0m, exit_code = " << ebreak_code << endl;
    }
    finish = true;
}


extern "C" int pmem_read_dpi(int raddr) {
    uint32_t addr = (uint32_t)raddr;
    static uint64_t latch_uptime = 0;

    if (addr == UPTIME_LO_ADDR) {
        latch_uptime = get_time_us() - boot_time_us;
        return (int)(latch_uptime & 0xffffffff);
    }
    if (addr == UPTIME_HI_ADDR) {
        return (int)(latch_uptime >> 32);
    }
    if (addr >= PMEM_BASE) {
        uint32_t offset = addr - PMEM_BASE;
        if ((offset >> 2) < pmem.size()) {
            return pmem[offset >> 2];
        }
    }
    return 0;
}

extern "C" void pmem_write_dpi(int waddr, int wdata, unsigned char wmask) {
    uint32_t addr = (uint32_t)waddr;

    if (addr == UART_ADDR) {
        for (int i = 0; i < 4; i++) {
            if (wmask & (1 << i)) {
                char ch = (wdata >> (i * 8)) & 0xFF;
                putchar(ch);
                fflush(stdout);
            }
        }
        return;
    }

    if (addr >= PMEM_BASE) {
        uint32_t offset = addr - PMEM_BASE;
        if ((offset >> 2) < pmem.size()) {
            uint32_t &word = pmem[offset >> 2];
            for (int i = 0; i < 4; i++) {
                if (wmask & (1 << i)) {
                    word = (word & ~(0xFF << (i * 8)))
                         | ((wdata >> (i * 8) & 0xFF) << (i * 8));
                }
            }
        }
        return;
    }
}

void execute_once(Vtop* top) {
    top->eval();
    top->clk = 1;
    top->eval();
    top->clk = 0;
    top->eval();
}

//test:
void setup_simple_memory_test() {
    for (int i = 0; i < 100; i++) pmem[i] = 0;
    pmem[0x000/4] = 0x010002B7;
    pmem[0x004/4] = 0x0AA00313;
    pmem[0x008/4] = 0x0062A223;
    pmem[0x00C/4] = 0x0042A403;
    pmem[0x010/4] = 0x00100073;
}

int main(int argc, char** argv) {
    
    struct timeval tv;
    gettimeofday(&tv, NULL);
    boot_time_us = tv.tv_sec * 1000000ULL + tv.tv_usec;

    Verilated::commandArgs(argc, argv);    // 初始化 Verilator 命令行参数
    
    // 使用绝对路径加载程序
    //const char* program_path = "/home/lz/ysyx-workbench/npc/mem.bin";  
    //load_binary(program_path);
    //pmem[0x1218/4] = 0x00100073; // ebreak 指令

    //setup_simple_memory_test();


    if (argc < 2) {
    std::cerr << "Usage: " << argv[0] << " <program.bin>" << std::endl;
    return 1;
    }

    const char* program_path = argv[1];
    load_binary(program_path);


    Vtop* top = new Vtop();
    top->clk = 0;
    top->rst = 1;
    top->eval();

    top->clk = 1;
    top->eval();

    top->clk = 0;
    top->eval();

    top->rst = 0;


    char line[128];
    printf("\n\033[1;32mNPC Debugger (SDB) Started!\033[0m\n");
    while (!finish) {
        printf("(npc) "); 
        if (fgets(line, sizeof(line), stdin) == NULL) break;

        char *arg = strtok(line, " \n");
        if (arg == NULL) continue;

        if (strcmp(arg, "q") == 0) { break; } 
        else if (strcmp(arg, "si") == 0) {
            char *n_str = strtok(NULL, " \n");
            int n = (n_str == NULL) ? 1 : atoi(n_str);
            for (int i = 0; i < n && !finish; i++) {
                execute_once(top);
                printf("  step %d: PC = 0x%08x\n", i + 1, top->pc);
            }
        } 
        else {
            printf("Unknown command: %s\n", arg);
        }
    }

    // 释放顶层模块
    delete top;
    return 0;
}
