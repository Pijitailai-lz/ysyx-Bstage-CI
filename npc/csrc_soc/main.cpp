#include "soc.h"

VysyxSoCFull *g_top = NULL;
uint64_t g_cycle = 0;
int      g_trap = 0;
uint32_t g_trap_pc = 0;
uint32_t g_trap_code = 0;

extern "C" void notify_ebreak(int ebreak_code, int pc) {
    g_trap = (ebreak_code == 0) ? 1 : -1;
    g_trap_pc = (uint32_t)pc;
    g_trap_code = (uint32_t)ebreak_code;
}

static const char *soc_logo =
"\n"
"██████╗ ██╗███████╗ ██████╗██╗   ██╗       ███████╗ ██████╗  ██████╗\n"
"██╔══██╗██║██╔════╝██╔════╝██║   ██║       ██╔════╝██╔═══██╗██╔════╝\n"
"██████╔╝██║███████╗██║     ██║   ██║█████╗ ███████╗██║   ██║██║     \n"
"██╔══██╗██║╚════██║██║     ╚██╗ ██╔╝╚════╝ ╚════██║██║   ██║██║     \n"
"██║  ██║██║███████║╚██████╗ ╚████╔╝        ███████║╚██████╔╝╚██████╗\n"
"╚═╝  ╚═╝╚═╝╚══════╝ ╚═════╝  ╚═══╝         ╚══════╝ ╚═════╝  ╚═════╝";


int main(int argc, char **argv) {
    const char *bin_file = NULL;

    for (int i = 1; i < argc; i++) {
        if (strstr(argv[i], ".bin")) {
            bin_file = argv[i];
        }
    }

    if (bin_file == NULL) {
        printf("Error: bin file is required!\n");
        return -1;
    }

    soc_load_image(bin_file);

    Verilated::commandArgs(argc, argv);

    VysyxSoCFull *top = new VysyxSoCFull();
    g_top = top;

    // SoC 顶层的外部输入: 串口不接收, 其余按键/GPIO 拉低
    top->externalPins_uart_rx  = 0;
    top->externalPins_gpio_in  = 0;
    top->externalPins_ps2_clk  = 0;
    top->externalPins_ps2_data = 0;

    printf("%s\n", soc_logo);
    printf("Welcome to \033[33;41mysyx\033[0m-soc!\n");

    soc_reset(top);
    printf("\033[1;32mSoC Reset Finished.\033[0m\n");

    sdb_mainloop();
    printf("SoC memory access: MROM %llu reads, flash %llu reads",
           (unsigned long long)g_mrom_reads, (unsigned long long)g_flash_reads);
    if (g_mrom_reads + g_flash_reads > 0) printf(" (first at 0x%08x)", g_first_read_addr);
    printf("\n");

    int trap = g_trap;
    int ret = 1;
    if (trap > 0) {
        printf("\033[1;32mHIT GOOD TRAP\033[0m at PC = 0x%08x, cycle %llu\n",
               g_trap_pc, (unsigned long long)g_cycle);
        ret = 0;
    } else if (trap < 0) {
        printf("\033[1;31mHIT BAD TRAP\033[0m at PC = 0x%08x, code: %d, cycle %llu\n",
               g_trap_pc, (int)g_trap_code, (unsigned long long)g_cycle);
    } else {
        printf("\033[1;33mSimulation stopped: no trap reached, %llu cycles simulated.\033[0m\n",
               (unsigned long long)g_cycle);
    }

    delete top;
    return ret;
}
