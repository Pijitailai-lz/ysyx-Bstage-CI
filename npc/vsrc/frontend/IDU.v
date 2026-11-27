`include "NPC_defines.v"

module ysyx_25110284_IDU (
  input clk,
  input rst,

  //IF的输入
  input if_to_id_valid,
  input if_to_id_bundle_t if_to_id_bits,

  //给IF的输入
  output id_to_if_stall,

  //寄存器提供的操作数
  input  [31:0] rs1_data,
  input  [31:0] rs2_data,

  //流水线控制
  input id_hazard,
  input ex_to_id_stall,
  input redirect_valid,

  //ID的输出
  output reg id_to_ex_valid,
  output var id_to_ex_bundle_t id_to_ex_bits,

  // 译码结果
  output inst_decode_bundle_t idu_bundle
);

  //译码信息
  wire [31:0] inst = if_to_id_bits.inst;
  wire [6:0] opcode = inst[6:0];
  wire [2:0] funct3 = inst[14:12];
  wire [11:0] imm_i = inst[31:20];
  wire [11:0] imm_s = {inst[31:25], inst[11:7]};
  wire [19:0] imm_u = inst[31:12];
  wire [19:0] imm_j = {inst[31], inst[19:12], inst[20], inst[30:21]};
  wire [12:0] imm_b = {inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};

  //指令类型
  wire is_itype = (opcode == 7'b0010011) ||  // addi sltiu andi srai xori srli slli ori slti
                  (opcode == 7'b0000011) ||  // load lw lbu lh lhu lb
                  (opcode == 7'b1100111) ||  // jalr
                  (opcode == 7'b1110011);    // csrrs csrrw

  wire is_stype = (opcode == 7'b0100011);    // store sw sb sh
  wire is_utype = (opcode == 7'b0110111) ||  // lui
                  (opcode == 7'b0010111);    // auipc
  wire is_rtype = (opcode == 7'b0110011) ||  // add sub sltu xor or sll slt sra srl
                  (opcode == 7'b1110011);    // mret
  wire is_jtype = (opcode == 7'b1101111);    // jal
  wire is_btype = (opcode == 7'b1100011);    // beq bne bgeu blt bltu bge

  //立即数
  wire [31:0] imm =
      is_jtype ? {{11{imm_j[19]}}, imm_j, 1'b0} :
      is_itype ? {{20{imm_i[11]}}, imm_i} :
      is_stype ? {{20{imm_s[11]}}, imm_s} :
      is_utype ? {imm_u, 12'b0} :
      is_btype ? {{19{imm_b[12]}}, imm_b} :
      32'b0;

  wire is_load  = (opcode == 7'b0000011);
  wire is_store = (opcode == 7'b0100011);

  wire is_add   = (opcode == 7'b0110011) && (funct3 == 3'b000) && (inst[31:25] == 7'b0000000);
  wire is_addi  = (opcode == 7'b0010011) && (funct3 == 3'b000);
  wire is_sltiu = (opcode == 7'b0010011) && (funct3 == 3'b011);
  wire is_sub   = (opcode == 7'b0110011) && (funct3 == 3'b000) && (inst[31:25] == 7'b0100000);
  wire is_lui   = (opcode == 7'b0110111);
  wire is_jalr  = (opcode == 7'b1100111) && (funct3 == 3'b000);
  wire is_ebreak = (inst == 32'h00100073);
  wire is_lbu   = is_load && (funct3 == 3'b100);
  wire is_lw    = is_load && (funct3 == 3'b010);
  wire is_sw    = is_store && (funct3 == 3'b010);
  wire is_sb    = is_store && (funct3 == 3'b000);
  wire is_auipc = (opcode == 7'b0010111);
  wire is_jal   = (opcode == 7'b1101111);
  wire is_beq   = (opcode == 7'b1100011) && (funct3 == 3'b000);
  wire is_bne   = (opcode == 7'b1100011) && (funct3 == 3'b001);
  wire is_sltu  = (opcode == 7'b0110011) && (funct3 == 3'b011);
  wire is_xor   = (opcode == 7'b0110011) && (funct3 == 3'b100);
  wire is_or    = (opcode == 7'b0110011) && (funct3 == 3'b110);
  wire is_srai  = (opcode == 7'b0010011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0100000);
  wire is_andi  = (opcode == 7'b0010011) && (funct3 == 3'b111);
  wire is_sll   = (opcode == 7'b0110011) && (funct3 == 3'b001) && (inst[31:25] == 7'b0000000);
  wire is_and   = (opcode == 7'b0110011) && (funct3 == 3'b111) && (inst[31:25] == 7'b0000000);
  wire is_xori  = (opcode == 7'b0010011) && (funct3 == 3'b100);
  wire is_srli  = (opcode == 7'b0010011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0000000);
  wire is_bgeu  = (opcode == 7'b1100011) && (funct3 == 3'b111);
  wire is_slli  = (opcode == 7'b0010011) && (funct3 == 3'b001) && (inst[31:25] == 7'b0000000);
  wire is_blt   = (opcode == 7'b1100011) && (funct3 == 3'b100);
  wire is_bltu  = (opcode == 7'b1100011) && (funct3 == 3'b110);
  wire is_bge   = (opcode == 7'b1100011) && (funct3 == 3'b101);
  wire is_slt   = (opcode == 7'b0110011) && (funct3 == 3'b010);
  wire is_sra   = (opcode == 7'b0110011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0100000);
  wire is_srl   = (opcode == 7'b0110011) && (funct3 == 3'b101) && (inst[31:25] == 7'b0000000);
  wire is_lh    = is_load && (funct3 == 3'b001);
  wire is_lhu   = is_load && (funct3 == 3'b101);
  wire is_sh    = is_store && (funct3 == 3'b001);
  wire is_ori   = (opcode == 7'b0010011) && (funct3 == 3'b110);
  wire is_lb    = is_load && (funct3 == 3'b000);
  wire is_slti  = (opcode == 7'b0010011) && (funct3 == 3'b010);
  wire is_csrrs = (opcode == 7'b1110011) && (funct3 == 3'b010);
  wire is_ecall = (inst == 32'h00000073);
  wire is_csrrw = (opcode == 7'b1110011) && (funct3 == 3'b001);
  wire is_mret  = (inst == 32'h30200073);
  wire is_fence_i = (inst == 32'h0000100f);

  wire illegal_inst = ~(is_add || is_addi || is_lui || is_jalr || is_ebreak || is_lbu || is_lw || is_sw || is_sb || is_auipc || is_jal|| is_sub||is_sltiu || is_beq || is_bne || is_sltu || is_xor || is_or || is_srai || is_andi || is_sll || is_and|| is_xori|| is_srli || is_bgeu || is_slli||is_blt||is_bltu||is_bge||is_slt||is_sra||is_srl||is_lh||is_lhu||is_sh||is_ori||is_lb||is_slti||is_csrrs || is_ecall || is_csrrw || is_mret || is_fence_i);

  //译码结果
  assign idu_bundle.imm          = imm;
  assign idu_bundle.is_load      = is_load;
  assign idu_bundle.is_store     = is_store;
  assign idu_bundle.is_add       = is_add;
  assign idu_bundle.is_addi      = is_addi;
  assign idu_bundle.is_sltiu     = is_sltiu;
  assign idu_bundle.is_sub       = is_sub;
  assign idu_bundle.is_lui       = is_lui;
  assign idu_bundle.is_jalr      = is_jalr;
  assign idu_bundle.is_ebreak    = is_ebreak;
  assign idu_bundle.is_lbu       = is_lbu;
  assign idu_bundle.is_lw        = is_lw;
  assign idu_bundle.is_sw        = is_sw;
  assign idu_bundle.is_sb        = is_sb;
  assign idu_bundle.is_auipc     = is_auipc;
  assign idu_bundle.is_jal       = is_jal;
  assign idu_bundle.is_beq       = is_beq;
  assign idu_bundle.is_bne       = is_bne;
  assign idu_bundle.is_sltu      = is_sltu;
  assign idu_bundle.is_xor       = is_xor;
  assign idu_bundle.is_or        = is_or;
  assign idu_bundle.is_srai      = is_srai;
  assign idu_bundle.is_andi      = is_andi;
  assign idu_bundle.is_sll       = is_sll;
  assign idu_bundle.is_and       = is_and;
  assign idu_bundle.is_xori      = is_xori;
  assign idu_bundle.is_srli      = is_srli;
  assign idu_bundle.is_bgeu      = is_bgeu;
  assign idu_bundle.is_slli      = is_slli;
  assign idu_bundle.is_blt       = is_blt;
  assign idu_bundle.is_bltu      = is_bltu;
  assign idu_bundle.is_bge       = is_bge;
  assign idu_bundle.is_slt       = is_slt;
  assign idu_bundle.is_sra       = is_sra;
  assign idu_bundle.is_srl       = is_srl;
  assign idu_bundle.is_lh        = is_lh;
  assign idu_bundle.is_lhu       = is_lhu;
  assign idu_bundle.is_sh        = is_sh;
  assign idu_bundle.is_ori       = is_ori;
  assign idu_bundle.is_lb        = is_lb;
  assign idu_bundle.is_slti      = is_slti;
  assign idu_bundle.is_csrrs     = is_csrrs;
  assign idu_bundle.is_ecall     = is_ecall;
  assign idu_bundle.is_csrrw     = is_csrrw;
  assign idu_bundle.is_mret      = is_mret;
  assign idu_bundle.is_fence_i   = is_fence_i;
  assign idu_bundle.illegal_inst = illegal_inst;

  //ID/EX 寄存器可以接收新指令
  wire id_to_ex_free = !id_to_ex_valid || !ex_to_id_stall;

  //当前指令本身具备进入 EX 的条件
  wire id_can_issue =
      if_to_id_valid && !id_hazard && !redirect_valid;
  wire id_to_ex_fire = id_to_ex_free && id_can_issue;


  //阻塞IF
  assign id_to_if_stall =
      !id_to_ex_free || id_hazard || redirect_valid;

  //ID/EX 流水寄存器
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      id_to_ex_valid <= 1'b0;
      id_to_ex_bits <= '0;
    end else if (id_to_ex_free) begin
      id_to_ex_valid <= id_can_issue;
      if (id_to_ex_fire) begin
        id_to_ex_bits.pc         <= if_to_id_bits.pc;
        id_to_ex_bits.inst       <= if_to_id_bits.inst;
        id_to_ex_bits.idu_bundle <= idu_bundle;
        id_to_ex_bits.rd         <= inst[11:7];
        id_to_ex_bits.rs1        <= inst[19:15];
        id_to_ex_bits.rs2        <= inst[24:20];
        id_to_ex_bits.rs1_data   <= rs1_data;
        id_to_ex_bits.rs2_data   <= rs2_data;
`ifndef YOSYS
        id_to_ex_bits.fetch_cycle <= if_to_id_bits.fetch_cycle;
`endif
      end
    end
  end

endmodule
