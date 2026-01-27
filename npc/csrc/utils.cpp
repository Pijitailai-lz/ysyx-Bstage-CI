#include "npc.h"

bool finish = false;
uint64_t boot_time_us = 0;
vector<uint32_t> pmem(102400000, 0);

uint64_t get_time_us() {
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

extern "C" void notify_ebreak(int ebreak_code, int pc) {
    if (ebreak_code == 0) {
        printf("\033[1;32mHIT GOOD TRAP\033[0m at PC = 0x%08x\n", (unsigned int)pc);
    } else {
        printf("\033[1;31mHIT BAD TRAP\033[0m at PC = 0x%08x, exit_code = %d\n", (unsigned int)pc, ebreak_code);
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
        if ((offset >> 2) < pmem.size()) return pmem[offset >> 2];
    }
    return 0;
}

extern "C" void pmem_write_dpi(int waddr, int wdata, unsigned char wmask) {
    uint32_t addr = (uint32_t)waddr;
    if (addr == UART_ADDR) {
        for (int i = 0; i < 4; i++) {
            if (wmask & (1 << i)) {
                char ch = (wdata >> (i * 8)) & 0xFF;
                putchar(ch); fflush(stdout);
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
                    word = (word & ~(0xFF << (i * 8))) | ((wdata >> (i * 8) & 0xFF) << (i * 8));
                }
            }
        }
    }
}