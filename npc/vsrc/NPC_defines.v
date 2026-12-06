`ifndef ysyx_25110284_NPC_DEFINES_V
`define ysyx_25110284_NPC_DEFINES_V

// 裸 RTL 默认作为 SoC 集成文件使用；独立 NPC 仿真必须显式定义 NPC_TARGET。
`ifdef NPC_TARGET
  `ifdef SOC_TARGET
    `error "NPC_TARGET and SOC_TARGET cannot both be defined"
  `endif
`else
  `ifndef SOC_TARGET
    `define SOC_TARGET
  `endif
`endif

//基础参数
`define ysyx_25110284_NPC_MEM_DELAY 3'd0

`ifdef NPC_TARGET
  `define ysyx_25110284_PC_START 32'h80000000
`elsif SOC_TARGET
  `define ysyx_25110284_PC_START 32'h30000000
`endif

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

// 随指令向流水线下游传递的异常信息。
typedef struct packed {
    logic       valid;
    logic [3:0] cause;
} exception_bundle_t;

// IF -> ID: 取指级送给译码级的一条指令。
typedef struct packed {
    logic [31:0] pc;
    logic [31:0] inst;
    exception_bundle_t exception;
    logic        bpu_hit;
    logic        bpu_taken;
    logic [31:0] bpu_target;
`ifndef YOSYS
    logic [63:0] fetch_cycle;
`endif
} if_to_id_bundle_t;

// ID -> EX: 译码结果和从寄存器堆读出的操作数。
typedef struct packed {
    logic [31:0] pc;
    logic [31:0] inst;
    inst_decode_bundle_t idu_bundle;
    logic  [4:0] rd;
    logic  [4:0] rs1;
    logic  [4:0] rs2;
    logic [31:0] rs1_data;
    logic [31:0] rs2_data;
    exception_bundle_t exception;
    logic        bpu_hit;
    logic        bpu_taken;
    logic [31:0] bpu_target;
`ifndef YOSYS
    logic [63:0] fetch_cycle;
`endif
} id_to_ex_bundle_t;

// EX -> LS: 运算结果、store 数据和后续写回需要的控制信息。
typedef struct packed {
    logic [31:0] pc;
    logic [31:0] inst;
    inst_decode_bundle_t idu_bundle;
    logic  [4:0] rd;
    logic [31:0] alu_result;
    logic [31:0] store_data;
    logic [31:0] CSR_alu_result;
    logic [31:0] next_pc;
    exception_bundle_t exception;
`ifndef YOSYS
    logic [63:0] fetch_cycle;
`endif
} ex_to_ls_bundle_t;

// LS -> WB: 原始的 ALU 结果和 load 返回的数据都保留，供 WB 选择。
typedef struct packed {
    logic [31:0] pc;
    logic [31:0] inst;
    inst_decode_bundle_t idu_bundle;
    logic  [4:0] rd;
    logic [31:0] alu_result;
    logic [31:0] load_data;
    logic [31:0] CSR_alu_result;
    logic [31:0] next_pc;
    exception_bundle_t exception;
`ifndef YOSYS
    logic [63:0] fetch_cycle;
`endif
} ls_to_wb_bundle_t;

function automatic logic inst_writes_rd(input inst_decode_bundle_t d);
    inst_writes_rd =
        d.is_add || d.is_addi || d.is_lui || d.is_load ||
        d.is_jalr || d.is_auipc || d.is_jal || d.is_sub ||
        d.is_sltiu || d.is_sltu || d.is_xor || d.is_or ||
        d.is_srai || d.is_andi || d.is_sll || d.is_and ||
        d.is_xori || d.is_srli || d.is_slli || d.is_slt ||
        d.is_sra || d.is_srl || d.is_ori || d.is_slti ||
        d.is_csrrs || d.is_csrrw;
endfunction

function automatic logic inst_uses_rs1(input inst_decode_bundle_t d);
    inst_uses_rs1 =
        d.is_load || d.is_store || d.is_jalr ||
        d.is_add || d.is_sub || d.is_sll || d.is_slt ||
        d.is_sltu || d.is_xor || d.is_srl || d.is_sra ||
        d.is_or || d.is_and || d.is_addi || d.is_slli ||
        d.is_slti || d.is_sltiu || d.is_xori || d.is_srli ||
        d.is_srai || d.is_ori || d.is_andi ||
        d.is_beq || d.is_bne || d.is_blt || d.is_bge ||
        d.is_bltu || d.is_bgeu || d.is_csrrs || d.is_csrrw;
endfunction

function automatic logic inst_uses_rs2(input inst_decode_bundle_t d);
    inst_uses_rs2 =
        d.is_store ||
        d.is_add || d.is_sub || d.is_sll || d.is_slt ||
        d.is_sltu || d.is_xor || d.is_srl || d.is_sra ||
        d.is_or || d.is_and ||
        d.is_beq || d.is_bne || d.is_blt || d.is_bge ||
        d.is_bltu || d.is_bgeu;
endfunction

function automatic logic inst_is_branch(input inst_decode_bundle_t d);
    inst_is_branch =
        d.is_beq || d.is_bne || d.is_blt || d.is_bge ||
        d.is_bltu || d.is_bgeu;
endfunction

function automatic logic inst_is_csr(input inst_decode_bundle_t d);
    //ecall和mret也依赖CSR状态，需要参与CSR顺序冒险
    inst_is_csr =
        d.is_csrrs || d.is_csrrw || d.is_ecall || d.is_mret;
endfunction

// ID 最终操作数来源。
`define ysyx_25110284_OPERAND_FROM_REG  2'd0
`define ysyx_25110284_OPERAND_FROM_EX   2'd1
`define ysyx_25110284_OPERAND_FROM_LS   2'd2
`define ysyx_25110284_OPERAND_FROM_WB   2'd3

// 流水级未向下游发送时的原因编码。
`define ysyx_25110284_STAGE_REASON_NO_INPUT  3'd0
`define ysyx_25110284_STAGE_REASON_REDIRECT  3'd1
`define ysyx_25110284_STAGE_REASON_EXCEPTION 3'd2
`define ysyx_25110284_STAGE_REASON_HAZARD    3'd3
`define ysyx_25110284_STAGE_REASON_DOWNSTREAM 3'd4
`define ysyx_25110284_STAGE_REASON_MEMORY    3'd5
`define ysyx_25110284_STAGE_REASON_OTHER     3'd6

`endif
