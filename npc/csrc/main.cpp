#include "npc.h"

int main(int argc, char** argv) {
    
    struct timeval tv;
    gettimeofday(&tv, NULL);
    boot_time_us = tv.tv_sec * 1000000ULL + tv.tv_usec;

    Verilated::commandArgs(argc, argv);  // 初始化 Verilator 命令行参数

    if (argc < 2) {
    std::cerr << "Usage: " << argv[0] << " <program.bin>" << std::endl;
    return 1;
    }

    const char* program_path = argv[1];
    load_binary(program_path);

    Vtop* top = new Vtop();
    top->clk = 0; top->rst = 1; top->eval();
    top->clk = 1; top->eval();
    top->clk = 0; top->eval();
    top->rst = 0;

    sdb_mainloop(top);

    // 释放顶层模块
    delete top;
    return 0;
}
