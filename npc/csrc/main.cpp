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

// 加载二进制文件到内存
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

    Verilated::commandArgs(argc, argv);    // 初始化 Verilator 命令行参数（用于调试/波形等）
    //Verilated::traceEverOn(true);          // 启用信号追踪（用于生成 VCD）
    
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

    // 创建 VCD 波形文件对象（用于 GTKWave 查看）
    //VerilatedVcdC* tfp = new VerilatedVcdC;
    //top->trace(tfp, 99);       // 追踪所有信号，深度设为 99
    //tfp->open("npc.vcd");      // 输出文件名

    // 初始状态：复位
    top->clk = 0;
    top->rst = 1;
    top->eval();

    top->clk = 1;
    top->eval();
    //if (tfp) tfp->dump(0);

    top->clk = 0;
    top->eval();

    top->rst = 0;

    // 开始仿真:
    int cycle = 0;
    while (!finish) {
        
        // 1. 触发所有组合逻辑（译码、ALU、控制信号等）
        top->eval();

        // 2. 时钟上升沿：寄存器更新（如 PC、寄存器堆等）
        top->clk = 1;
        top->eval();
        //if (tfp) tfp->dump(cycle * 2 + 1);  // 记录上升沿波形

        if (finish) {
            break;   // 立刻退出，不再打印 PC
        }   

        //  cout << "[Cycle " << dec << cycle
        // << "] PC = 0x" << hex << top->pc << dec << endl;

        // 3. 时钟下降沿：完成一个完整时钟周期
        top->clk = 0;
        top->eval();
        //if (tfp) tfp->dump(cycle * 2 + 2);  // 记录下降沿波形

        cycle++;
        //if (cycle > 999990) {
        //    cout << "Simulation timeout, ending..." << endl;
        //    break;
        //}
    }

    // 关闭并释放波形文件资源
    //if (tfp) {
    //    tfp->close();
    //    cout << "Waveform written to npc.vcd" << endl;
    //    delete tfp;
    //}

    // 释放顶层模块
    delete top;
    return 0;
}