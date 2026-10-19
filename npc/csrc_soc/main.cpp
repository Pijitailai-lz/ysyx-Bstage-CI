#include "soc.h"

VysyxSoCFull *g_top = NULL;
uint64_t g_cycle = 0;
long img_size = 0;
#ifdef CONFIG_SOC_DIFFTEST
bool is_skip_difftest = false;
#endif
SoC_State SoC_state = { .state = SoC_STOP };

extern "C" void notify_ebreak(int ebreak_code, int pc) {
    SoC_state.state    = SoC_END;
    SoC_state.halt_pc  = (uint32_t)pc;
    SoC_state.halt_ret = (uint32_t)ebreak_code;
}

static const char *soc_logo =
"\n"
"██████╗ ██╗███████╗ ██████╗██╗   ██╗       ███████╗ ██████╗  ██████╗\n"
"██╔══██╗██║██╔════╝██╔════╝██║   ██║       ██╔════╝██╔═══██╗██╔════╝\n"
"██████╔╝██║███████╗██║     ██║   ██║█████╗ ███████╗██║   ██║██║     \n"
"██╔══██╗██║╚════██║██║     ╚██╗ ██╔╝╚════╝ ╚════██║██║   ██║██║     \n"
"██║  ██║██║███████║╚██████╗ ╚████╔╝        ███████║╚██████╔╝╚██████╗\n"
"╚═╝  ╚═╝╚═╝╚══════╝ ╚═════╝  ╚═══╝         ╚══════╝ ╚═════╝  ╚═════╝";

static void welcome() {
    printf("\033[1;5;36m%s\033[0m\n", soc_logo);
    printf("Welcome to \033[33;41mysyx\033[0m-soc!\n");
}


int main(int argc, char **argv) {
    const char *bin_file = NULL;
#ifdef CONFIG_SOC_DIFFTEST
    char *diff_so_file = NULL;
#endif

    for (int i = 1; i < argc; i++) {
        if (strstr(argv[i], ".bin")) {
            bin_file = argv[i];
        }
#ifdef CONFIG_SOC_DIFFTEST
        else if (strcmp(argv[i], "--diff") == 0 && i + 1 < argc) {
            diff_so_file = argv[++i];
        }
#endif
    }

    if (bin_file == NULL) {
        printf("Error: bin file is required!\n");
        return -1;
    }
    img_size=soc_load_image(bin_file);

    Verilated::commandArgs(argc, argv);

    VysyxSoCFull *top = new VysyxSoCFull();
    g_top = top;

    welcome();
    soc_reset(top);


    // Flash 偏移 0 放置 char-test 的 16 字节机器码，其余位置填 0xff。
    flash = {
        0xb7, 0x07, 0x00, 0x10,
        0x13, 0x07, 0x10, 0x04,
        0x23, 0x80, 0xe7, 0x00,
        0x6f, 0x00, 0x00, 0x00
    };
    flash.resize(1024 * 1024, 0xff);
    
#ifdef CONFIG_SOC_DIFFTEST
    if (diff_so_file != NULL) {
        init_difftest(diff_so_file, img_size);
    }
#endif

    sdb_mainloop();
    printf("SoC memory access: MROM %llu reads, flash %llu reads",
           (unsigned long long)g_mrom_reads, (unsigned long long)g_flash_reads);
    if (g_mrom_reads + g_flash_reads > 0) printf(" (first at 0x%08x)", g_first_read_addr);
    printf("\n");

    int ret = 1;
    if (SoC_state.state == SoC_END) {
        if (SoC_state.halt_ret == 0) {
            printf("\033[1;32mHIT GOOD TRAP\033[0m at PC = 0x%08x, cycle %llu\n",
                   SoC_state.halt_pc, (unsigned long long)g_cycle);
            ret = 0;
        } else {
            printf("\033[1;31mHIT BAD TRAP\033[0m at PC = 0x%08x, code: %d, cycle %llu\n",
                   SoC_state.halt_pc, (int)SoC_state.halt_ret, (unsigned long long)g_cycle);
        }
    } else if (SoC_state.state == SoC_ABORT) {
        printf("\033[1;31m[Difftest] ABORT: 状态不一致, 仿真已停止\033[0m\n");
    } else {
        printf("\033[1;33mSimulation stopped: no trap reached, %llu cycles simulated.\033[0m\n",
               (unsigned long long)g_cycle);
    }

    delete top;
    return ret;
}
