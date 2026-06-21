`ifndef NPC_DEFINES_V
`define NPC_DEFINES_V

//SimpleBus 访存延迟
`define NPC_MEM_DELAY 3'd0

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

    // System
    logic is_ebreak;

    // Validity
    logic illegal_inst;
} inst_decode_bundle_t;

`endif
