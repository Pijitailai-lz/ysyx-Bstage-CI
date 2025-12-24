#include <iostream>
#include <vector>
#include <cstdint>
#include <cstdio>
#include <cstring>
#include "Vtop.h"              // 由 Verilator 生成的顶层模块头文件
#include "verilated.h"         // Verilator 运行时库
#include "verilated_vcd_c.h"   // VCD 波形文件支持

using namespace std;

// 全局变量用于控制仿真结束
static bool finish = false;

vector<uint32_t> pmem(102400000, 0);

// 加载二进制文件到内存
void load_binary(const char *filename) {
    FILE *file = fopen(filename, "rb");
    if (!file) {
        cerr << "Error: Cannot open file " << filename << endl;
        exit(1);
    }
    
    // 读取二进制数据到内存（按字读取）
    size_t words_read = fread(pmem.data(), sizeof(uint32_t), pmem.size(), file);
    cout << "Loaded " << words_read << " words from " << filename << " into memory" << endl;
    fclose(file);
}

// 内存写入函数（仅支持字对齐地址）
void pmem_write(uint32_t addr, uint32_t data) {
    // 检查地址是否 4 字节对齐，且未越界
    if ((addr & 0x3) == 0 && addr < pmem.size() * 4) {
        cout << "Writing 0x" << hex << data 
             << " to memory[" << (addr >> 2) << "]" << endl;
        pmem[addr >> 2] = data;
    }
}

// 内存读取函数（仅支持字对齐地址）
uint32_t pmem_read(uint32_t addr) {
    if ((addr & 0x3) == 0 && addr < pmem.size() * 4) {
        uint32_t data = pmem[addr >> 2];
        // 可选：打印读取日志（调试用）
        // cout << "Reading 0x" << hex << data 
        //      << " from memory[" << (addr >> 2) << "]" << endl;
        return data;
    }
    return 0;  // 地址非法时返回 0
}

// DPI-C 函数实现
extern "C" void notify_ebreak() {
    cout << "EBREAK instruction executed, ending simulation..." << endl;

    uint32_t addr = 0x01000004;
    uint32_t word = pmem[addr >> 2];
printf("word = 0x%08x\n", word);
printf("byte0 = 0x%02x\n", (word >> 0) & 0xff);
printf("byte1 = 0x%02x\n", (word >> 8) & 0xff);
printf("byte2 = 0x%02x\n", (word >> 16) & 0xff);
printf("byte3 = 0x%02x\n", (word >> 24) & 0xff);


    finish = true;
}


extern "C" int pmem_read_dpi(int raddr) {
    return pmem_read(raddr);
}

extern "C" void pmem_write_dpi(int waddr, int wdata, char wmask) {
    // 总是往地址为`waddr & ~0x3u`的4字节按写掩码`wmask`写入`wdata`
    uint32_t aligned_addr = waddr & ~0x3u;
    if (aligned_addr < pmem.size() * 4) {
        uint32_t& mem_word = pmem[aligned_addr >> 2];
        for (int i = 0; i < 4; i++) {
            if (wmask & (1 << i)) {
                mem_word = (mem_word & ~(0xFF << (i * 8))) | (((wdata >> (i * 8)) & 0xFF) << (i * 8));
            }
        }
        cout << "Writing to memory[" << (aligned_addr >> 2) << "] = 0x" << hex << mem_word << dec << endl;
    }
}

// 在 load_binary 函数之后添加
void setup_simple_memory_test() {
    // 清空前 100 个字
    for (int i = 0; i < 100; i++) pmem[i] = 0;

    // ----------------------------
    // t0 = 0x10000000
    // ----------------------------
    pmem[0x000/4] = 0x010002B7;  // lui x5, 0x10000

    // ----------------------------
    // t1 = 0xAA
    // ----------------------------
    pmem[0x004/4] = 0x0AA00313;  // addi x6, x0, 0xAA

    // ----------------------------
    // sw x6, 4(x5)
    // ----------------------------
    pmem[0x008/4] = 0x0062A223;  // sw x6, 4(x5)

    // ----------------------------
    // lw x8, 4(x5)
    // ----------------------------
    pmem[0x00C/4] = 0x0042A403;  // lw x8, 4(x5)

    // ----------------------------
    // ebreak
    // ----------------------------
    pmem[0x010/4] = 0x00100073;
}



int main(int argc, char** argv) {
    // 初始化 Verilator 命令行参数（用于调试/波形等）
    Verilated::commandArgs(argc, argv);
    Verilated::traceEverOn(true);  // 启用信号追踪（用于生成 VCD）
    
    // 使用绝对路径加载程序
    const char* program_path = "/home/lz/ysyx-workbench/npc/mem.bin";
    load_binary(program_path);
    
    pmem[0x1218/4] = 0x00100073; // ebreak 指令
    //setup_simple_memory_test();


    
    Vtop* top = new Vtop();

    // 创建 VCD 波形文件对象（用于 GTKWave 查看）
    VerilatedVcdC* tfp = new VerilatedVcdC;
    top->trace(tfp, 99);   // 追踪所有信号，深度设为 99
    tfp->open("npc.vcd");  // 输出文件名

    // 初始状态：复位
    top->clk = 0;
    top->rst = 1;          // 复位有效
    top->eval();           // 执行组合逻辑
    if (tfp) tfp->dump(0); // 记录初始时刻波形
    top->rst = 0;          // 释放复位

    // 开始仿真：运行直到检测到 ebreak
    int cycle = 0;
    while (!finish) {
        // 1. 根据当前 PC 从内存中取出指令
        //top->inst = pmem_read(top->pc);

        // 2. 触发所有组合逻辑（译码、ALU、控制信号等）
        top->eval();

    

        // 4. 时钟上升沿：寄存器更新（如 PC、寄存器堆等）
        top->clk = 1;
        top->eval();
        if (tfp) tfp->dump(cycle * 2 + 1);  // 记录上升沿波形

        if (finish) {
            break;   // 立刻退出，不再打印 PC
        }   
          cout << "[Cycle " << dec << cycle
         << "] PC = 0x" << hex << top->pc << dec << endl;

        // 5. 时钟下降沿：完成一个完整时钟周期
        top->clk = 0;
        top->eval();
        if (tfp) tfp->dump(cycle * 2 + 2);  // 记录下降沿波形

        cycle++;
        
        // 安全保护：防止无限循环
        if (cycle > 7000) {
            cout << "Simulation timeout, ending..." << endl;
            break;
        }
    }

    // 关闭并释放波形文件资源
    if (tfp) {
        tfp->close();
        cout << "Waveform written to npc.vcd" << endl;
        delete tfp;
    }

    // 释放顶层模块
    delete top;
    return 0;
}