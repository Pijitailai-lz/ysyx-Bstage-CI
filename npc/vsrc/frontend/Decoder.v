`include "NPC_defines.v"

module ysyx_25110284_Decoder (
  input [31:0] inst,
  output inst_decode_bundle_t idu_bundle
);

  wire [6:0] opcode = inst[6:0];
  wire [2:0] funct3 = inst[14:12];
  wire       funct7_5 = inst[30];

  wire [11:0] imm_i = inst[31:20];
  wire [11:0] imm_s = {inst[31:25], inst[11:7]};
  wire [19:0] imm_u = inst[31:12];
  wire [19:0] imm_j = {inst[31], inst[19:12], inst[20], inst[30:21]};
  wire [12:0] imm_b = {inst[31], inst[7], inst[30:25], inst[11:8], 1'b0};

  reg [5:0] op;

  always @(*) begin
    op = `YSYX_OP_INVALID;

    case (opcode)
      // 寄存器-寄存器运算
      7'b0110011: begin
        case (funct3)
          3'b000: op = funct7_5 ? `YSYX_OP_SUB  : `YSYX_OP_ADD;
          3'b001: op = `YSYX_OP_SLL;
          3'b010: op = `YSYX_OP_SLT;
          3'b011: op = `YSYX_OP_SLTU;
          3'b100: op = `YSYX_OP_XOR;
          3'b101: op = funct7_5 ? `YSYX_OP_SRA  : `YSYX_OP_SRL;
          3'b110: op = `YSYX_OP_OR;
          3'b111: op = `YSYX_OP_AND;
          default: ;
        endcase
      end

      // 寄存器-立即数运算
      7'b0010011: begin
        case (funct3)
          3'b000: op = `YSYX_OP_ADDI;
          3'b001: op = `YSYX_OP_SLLI;
          3'b010: op = `YSYX_OP_SLTI;
          3'b011: op = `YSYX_OP_SLTIU;
          3'b100: op = `YSYX_OP_XORI;
          3'b101: op = funct7_5 ? `YSYX_OP_SRAI : `YSYX_OP_SRLI;
          3'b110: op = `YSYX_OP_ORI;
          3'b111: op = `YSYX_OP_ANDI;
          default: ;
        endcase
      end

      // Load
      7'b0000011: begin
        case (funct3)
          3'b000: op = `YSYX_OP_LB;
          3'b001: op = `YSYX_OP_LH;
          3'b010: op = `YSYX_OP_LW;
          3'b100: op = `YSYX_OP_LBU;
          3'b101: op = `YSYX_OP_LHU;
          default: ;
        endcase
      end

      // Store
      7'b0100011: begin
        case (funct3)
          3'b000: op = `YSYX_OP_SB;
          3'b001: op = `YSYX_OP_SH;
          3'b010: op = `YSYX_OP_SW;
          default: ;
        endcase
      end

      // Branch
      7'b1100011: begin
        case (funct3)
          3'b000: op = `YSYX_OP_BEQ;
          3'b001: op = `YSYX_OP_BNE;
          3'b100: op = `YSYX_OP_BLT;
          3'b101: op = `YSYX_OP_BGE;
          3'b110: op = `YSYX_OP_BLTU;
          3'b111: op = `YSYX_OP_BGEU;
          default: ;
        endcase
      end

      // U/J 型
      7'b0110111: op = `YSYX_OP_LUI;
      7'b0010111: op = `YSYX_OP_AUIPC;
      7'b1101111: op = `YSYX_OP_JAL;

      7'b1100111:
        if (funct3 == 3'b000)
          op = `YSYX_OP_JALR;

      // CSR 和系统指令
      7'b1110011: begin
        case (funct3)
          3'b001: op = `YSYX_OP_CSRRW;
          3'b010: op = `YSYX_OP_CSRRS;
          3'b000:
            if (inst == 32'h0000_0073)
              op = `YSYX_OP_ECALL;
            else if (inst == 32'h0010_0073)
              op = `YSYX_OP_EBREAK;
            else if (inst == 32'h3020_0073)
              op = `YSYX_OP_MRET;
          default: ;
        endcase
      end

      7'b0001111:
        if (inst == 32'h0000_100f)
          op = `YSYX_OP_FENCE_I;

      default: ;
    endcase
  end

  // 立即数格式由 opcode 决定。
  wire [31:0] imm =
      opcode == 7'b1101111 ? {{11{imm_j[19]}}, imm_j, 1'b0} :
      opcode == 7'b1100011 ? {{19{imm_b[12]}}, imm_b} :
      opcode == 7'b0100011 ? {{20{imm_s[11]}}, imm_s} :
      (opcode == 7'b0110111 || opcode == 7'b0010111) ? {imm_u, 12'b0} :
      (opcode == 7'b0010011 || opcode == 7'b0000011 ||
       opcode == 7'b1100111 || opcode == 7'b1110011)
          ? {{20{imm_i[11]}}, imm_i} :
            32'b0;

  assign idu_bundle.imm = imm;
  assign idu_bundle.op = op;
  assign idu_bundle.illegal_inst = (op == `YSYX_OP_INVALID);

endmodule
