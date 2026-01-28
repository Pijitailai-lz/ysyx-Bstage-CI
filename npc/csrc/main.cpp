#include "npc.h"

Vtop* g_top = NULL;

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
    g_top = top;
    reset(top);

#ifdef CONFIG_ITRACE
    init_disasm();
#endif

#ifdef CONFIG_FTRACE
    const char* elf_file = (argc >= 3) ? argv[2] : NULL;
    if (elf_file != NULL) {
        init_ftrace(elf_file);
    } else {
        printf("\033[1;33m[ftrace] Warning: No ELF file provided, ftrace disabled.\033[0m\n");
    }
#endif

    printf("\033[1;32mNPC Reset Finished.\033[0m\n");
    sdb_mainloop();

    delete top;
    return 0;
}
