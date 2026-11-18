#ifndef NPC_STATISTICS_TYPES_H
#define NPC_STATISTICS_TYPES_H

#include <cstdint>

typedef struct {
    uint64_t ifu_fetch;
    uint64_t ifu_no_fetch;
    uint64_t icache_hit;
    uint64_t icache_miss;
    uint64_t icache_bypass;
    uint64_t ifu_ar_wait_cycles;
    uint64_t ifu_r_wait_cycles;
    uint64_t ifu_ar_fire_cycles;
    uint64_t ifu_lsu_block_cycles;
    uint64_t icache_lookup_cycles;
    uint64_t icache_hit_resp_cycles;
    uint64_t icache_fill_resp_cycles;
    uint64_t icache_bypass_resp_cycles;
    uint64_t icache_miss_wait_cycles;
    uint64_t ifu_other_cycles;
    uint64_t committed;
    uint64_t lsu_load_data;
    uint64_t lsu_store_done;
    uint64_t lsu_load_latency;
    uint64_t lsu_store_latency;
    uint64_t compute;
    uint64_t load;
    uint64_t store;
    uint64_t branch;
    uint64_t jump;
    uint64_t csr;
    uint64_t system;
    uint64_t illegal;
    uint64_t category_cycles[8];
} StatisticsData;

#endif
