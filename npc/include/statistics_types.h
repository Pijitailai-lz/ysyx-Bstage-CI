#ifndef NPC_STATISTICS_TYPES_H
#define NPC_STATISTICS_TYPES_H

#include <cstdint>

enum IfuObserveStatus {
    IFU_OBS_FETCH = 0,
    IFU_OBS_STALL = 1,
    IFU_OBS_AR_WAIT = 2,
    IFU_OBS_R_WAIT = 3,
    IFU_OBS_AR_FIRE = 4,
    IFU_OBS_LOOKUP = 5,
    IFU_OBS_HIT_RESP = 6,
    IFU_OBS_FILL_RESP = 7,
    IFU_OBS_BYPASS_RESP = 8,
    IFU_OBS_OTHER = 9,
};

enum IfuCacheResult {
    IFU_CACHE_NONE = 0,
    IFU_CACHE_HIT = 1,
    IFU_CACHE_MISS = 2,
    IFU_CACHE_BYPASS = 3,
};

enum LsuObserveType {
    LSU_OBS_NONE = 0,
    LSU_OBS_LOAD = 1,
    LSU_OBS_STORE = 2,
};

typedef struct {
    uint64_t ifu_fetch;
    uint64_t ifu_no_fetch;
    uint64_t icache_hit;
    uint64_t icache_miss;
    uint64_t icache_bypass;
    uint64_t ifu_ar_wait_cycles;
    uint64_t ifu_r_wait_cycles;
    uint64_t ifu_ar_fire_cycles;
    uint64_t ifu_stall_cycles;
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
