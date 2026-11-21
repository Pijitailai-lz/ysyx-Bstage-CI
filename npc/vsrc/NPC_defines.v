`ifndef NPC_DEFINES_V
`define NPC_DEFINES_V

//访存延迟
`define NPC_MEM_DELAY 3'd0

// AXI 主机到从机的信号捆。当前 NPC 只发起单拍事务，
// 但这里保留完整 AXI4 顶层接口需要的 ID/LEN/SIZE/BURST/LAST 信号。
typedef struct packed {
    // 写地址通道
    logic        awvalid;
    logic [31:0] awaddr;
    logic  [3:0] awid;
    logic  [7:0] awlen;
    logic  [2:0] awsize;
    logic  [1:0] awburst;

    // 写数据通道
    logic        wvalid;
    logic [31:0] wdata;
    logic  [3:0] wstrb;
    logic        wlast;

    // 写响应通道
    logic        bready;

    // 读地址通道
    logic        arvalid;
    logic [31:0] araddr;
    logic  [3:0] arid;
    logic  [7:0] arlen;
    logic  [2:0] arsize;
    logic  [1:0] arburst;

    // 读数据通道
    logic        rready;
} axi_m2s_bundle_t;

// AXI 从机到主机的信号捆。
typedef struct packed {
    // 写地址、写数据通道
    logic        awready;
    logic        wready;

    // 写响应通道
    logic        bvalid;
    logic  [1:0] bresp;
    logic  [3:0] bid;

    // 读地址通道
    logic        arready;

    // 读数据通道
    logic        rvalid;
    logic  [1:0] rresp;
    logic [31:0] rdata;
    logic        rlast;
    logic  [3:0] rid;
} axi_s2m_bundle_t;

//译码信号捆
typedef struct packed {
    // 立即数
    logic [31:0] imm;

    // R-type
    logic is_add;
    logic is_sub;
    logic is_sll;
    logic is_slt;
    logic is_sltu;
    logic is_xor;
    logic is_srl;
    logic is_sra;
    logic is_or;
    logic is_and;

    // I-type arithmetic
    logic is_addi;
    logic is_slli;
    logic is_slti;
    logic is_sltiu;
    logic is_xori;
    logic is_srli;
    logic is_srai;
    logic is_ori;
    logic is_andi;

    // I-type load
    logic is_load;
    logic is_lb;
    logic is_lh;
    logic is_lw;
    logic is_lbu;
    logic is_lhu;

    // S-type store
    logic is_store;
    logic is_sb;
    logic is_sh;
    logic is_sw;

    // B-type branch
    logic is_beq;
    logic is_bne;
    logic is_blt;
    logic is_bge;
    logic is_bltu;
    logic is_bgeu;

    // U-type
    logic is_lui;
    logic is_auipc;

    // J-type / I-type jump
    logic is_jal;
    logic is_jalr;

    // CSR
    logic is_csrrs;
    logic is_csrrw;
    logic is_ecall;
    logic is_mret;
    logic is_fence_i;

    // System
    logic is_ebreak;

    // Validity
    logic illegal_inst;
} inst_decode_bundle_t;

`endif
