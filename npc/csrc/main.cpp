#include "npc.h"

Vtop* g_top = NULL;
long img_size = 0;
bool is_skip_difftest = false;
NPCState npc_state = { .state = NPC_STOP };

const char *npc_logo =
"\n"
"██████╗ ██╗███████╗ ██████╗██╗   ██╗      ███╗   ██╗██████╗  ██████╗\n"
"██╔══██╗██║██╔════╝██╔════╝██║   ██║      ████╗  ██║██╔══██╗██╔════╝\n"
"██████╔╝██║███████╗██║     ██║   ██║█████╗██╔██╗ ██║██████╔╝██║  \n"
"██╔══██╗██║╚════██║██║     ╚██╗ ██╔╝╚════╝██║╚██╗██║██╔═══╝ ██║ \n"
"██║  ██║██║███████║╚██████╗ ╚████╔╝       ██║ ╚████║██║     ╚██████╗\n"
"╚═╝  ╚═╝╚═╝╚══════╝ ╚═════╝  ╚═══╝        ╚═╝  ╚═══╝╚═╝      ╚═════╝";

static void welcome() {
    printf("\033[1;5;36m%s\033[0m\n", npc_logo);
    printf("Welcome to \033[33;41mysyx\033[0m-npc!\n");
}

int main(int argc, char** argv) {

    struct timeval tv;
    gettimeofday(&tv, NULL);
    boot_time_us = tv.tv_sec * 1000000ULL + tv.tv_usec;

    Verilated::commandArgs(argc, argv);  // 初始化 Verilator 命令行参数

    char *bin_file = NULL;
    char *elf_file = NULL;
    char *diff_so_file = NULL;
    init_disasm();

    for (int i = 1; i < argc; i++) {
        if (strcmp(argv[i], "--diff") == 0 && i + 1 < argc) {
            diff_so_file = argv[++i];
        }
        else if (strstr(argv[i], ".bin")) {
            bin_file = argv[i];
        }
        else if (strstr(argv[i], ".elf")) {
            elf_file = argv[i];
        }
    }

    if (bin_file != NULL) {
        img_size=load_binary(bin_file);
    } else {
        printf("Error: bin file is required!\n");
        return -1;
    }

    Vtop* top = new Vtop();
    g_top = top;
    npc_state.state = NPC_STOP;
    init_device();
    reset(top);
    
#ifdef CONFIG_FTRACE
    if (elf_file != NULL) {
        init_ftrace(elf_file);
    } else {
        printf("\033[1;33m[ftrace] Warning: No ELF file provided, ftrace disabled.\033[0m\n");
    }
#endif

#ifdef CONFIG_DIFFTEST
    if (diff_so_file != NULL) {
        init_difftest(diff_so_file, img_size);
    }
#endif

    welcome();
    
    printf("\033[1;32mNPC Reset Finished.\033[0m\n");

    sdb_mainloop();
    int ret = (npc_state.state == NPC_END && npc_state.halt_ret == 0) ? 0 : 1;

    delete top;
    return ret;
}
