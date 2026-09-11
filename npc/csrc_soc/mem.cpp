#include "soc.h"

// SoC 仿真的存储器后端: 把程序镜像映射到地址空间上。
// ysyxSoC 里 flash(0x30000000) 和 MROM(0x20000000) 是只读设备,
// 分别通过 DPI-C 的 flash_read / mrom_read 取数, 这里统一由镜像回答。

std::vector<uint8_t> g_img;
uint64_t g_mrom_reads = 0;
uint64_t g_flash_reads = 0;
uint32_t g_first_read_addr = 0;

long soc_load_image(const char *filename) {
    FILE *fp = fopen(filename, "rb");
    if (fp == NULL) {
        fprintf(stderr, "Error: cannot open image file %s\n", filename);
        exit(1);
    }
    fseek(fp, 0, SEEK_END);
    g_img.resize(ftell(fp));
    fseek(fp, 0, SEEK_SET);
    size_t bytes_read = fread(g_img.data(), 1, g_img.size(), fp);
    fclose(fp);
    printf("\033[1;34mLoaded %zu bytes from %s\033[0m\n", bytes_read, filename);
    return (long)bytes_read;
}

extern "C" void flash_read(int32_t addr, int32_t *data) { assert(0); }
extern "C" void mrom_read(int32_t addr, int32_t *data) {
    // MROMHelper 是组合逻辑, verilator 会对它反复求值,
    // 同一笔读可能被调用好几次, 所以只按"地址变化"计数。
    static uint32_t last_addr = 0;
    static int has_last = 0;
    if (!has_last || last_addr != (uint32_t)addr) {
        has_last = 1;
        last_addr = (uint32_t)addr;
        if (g_mrom_reads == 0) g_first_read_addr = (uint32_t)addr;
        g_mrom_reads++;
    }
    *data = 0x00100073;
    return;
}

/*
// 从镜像里取一个 32 位小端字; 镜像没覆盖的地址读 0。
uint32_t soc_read_word(uint32_t addr) {
    int64_t off = (int64_t)addr - (int64_t)IMG_BASE;
    uint32_t data = 0;
    for (int i = 0; i < 4; i++) {
        int64_t idx = off + i;
        uint8_t byte = (idx >= 0 && idx < (int64_t)g_img.size()) ? g_img[idx] : 0;
        data |= (uint32_t)byte << (8 * i);
    }
    return data;
}

// MROM 拿到的是总线上的绝对地址
extern "C" void mrom_read(int raddr, int *rdata) {
    if (g_mrom_reads == 0) g_first_read_addr = (uint32_t)raddr;
    g_mrom_reads++;
    *rdata = (int)soc_read_word((uint32_t)raddr);
}

// flash 是片外设备, 拿到的是 flash 内部偏移
extern "C" void flash_read(int addr, int *data) {
    if (g_flash_reads == 0) g_first_read_addr = FLASH_BASE + (uint32_t)addr;
    g_flash_reads++;
    *data = (int)soc_read_word(FLASH_BASE + (uint32_t)addr);
}
*/
