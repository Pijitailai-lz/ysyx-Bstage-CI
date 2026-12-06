#ifndef NPC_STATISTICS_TYPES_H
#define NPC_STATISTICS_TYPES_H

#include <cstdint>

enum IfuPctraceStatus {
    IFU_PCTRACE_FETCH = 0,
    IFU_PCTRACE_STALL = 1,
    IFU_PCTRACE_AR_WAIT = 2,
    IFU_PCTRACE_R_WAIT = 3,
    IFU_PCTRACE_AR_FIRE = 4,
    IFU_PCTRACE_LOOKUP = 5,
    IFU_PCTRACE_HIT_RESP = 6,
    IFU_PCTRACE_FILL_RESP = 7,
    IFU_PCTRACE_BYPASS_RESP = 8,
    IFU_PCTRACE_OTHER = 9,
};

enum IfuCacheResult {
    IFU_CACHE_NONE = 0,
    IFU_CACHE_HIT = 1,
    IFU_CACHE_MISS = 2,
    IFU_CACHE_BYPASS = 3,
};

enum LsuAccessType {
    LSU_ACCESS_NONE = 0,
    LSU_ACCESS_LOAD = 1,
    LSU_ACCESS_STORE = 2,
};

enum StageIndex {
    STAGE_IF,
    STAGE_ID,
    STAGE_EX,
    STAGE_LS,
    STAGE_COUNT,
};

enum StageNoSendReason {
    STAGE_NO_INPUT,
    STAGE_REDIRECT,
    STAGE_EXCEPTION,
    STAGE_HAZARD,
    STAGE_DOWNSTREAM,
    STAGE_MEMORY,
    STAGE_OTHER,
    STAGE_REASON_COUNT,
};

typedef struct {
    uint64_t icache_hit;
    uint64_t icache_miss;
    uint64_t icache_bypass;
    uint64_t icache_miss_wait_cycles;
    uint64_t bpu_predictions;
    uint64_t bpu_btb_hits;
    uint64_t bpu_correct;
    uint64_t bpu_wrong;
    uint64_t bpu_branch_predictions;
    uint64_t bpu_branch_btb_hits;
    uint64_t bpu_branch_correct;
    uint64_t bpu_branch_wrong;
    uint64_t bpu_jal_predictions;
    uint64_t bpu_jal_btb_hits;
    uint64_t bpu_jal_correct;
    uint64_t bpu_jal_wrong;
    uint64_t bpu_jalr_predictions;
    uint64_t bpu_jalr_btb_hits;
    uint64_t bpu_jalr_correct;
    uint64_t bpu_jalr_wrong;
    uint64_t stage_no_send[STAGE_COUNT][STAGE_REASON_COUNT];
    uint64_t committed;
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
