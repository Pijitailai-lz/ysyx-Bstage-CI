`include "NPC_defines.v"

module ysyx_25110284_EXU (
  input [31:0] pc,          // 当前指令的地址
  input inst_decode_bundle_t idu_bundle,  // 译码信号捆

  input [31:0] CSR_rdata,   // csr 寄存器的值
  input [31:0] rs1_data,    // 寄存器 rs1 的值
  input [31:0] rs2_data,    // 寄存器 rs2 的值

  output reg [31:0] CSR_alu_result,  // csr 寄存器写入数据
  output reg [31:0] alu_result  // 运算结果（计算结果/地址）
);

  always @(*) begin
  alu_result = 32'h0;
  CSR_alu_result = 32'h0;

  case (1'b1)
    (idu_bundle.is_add || idu_bundle.is_sub):
    alu_result = idu_bundle.is_add ? (rs1_data + rs2_data) : (rs1_data - rs2_data);

    (idu_bundle.is_addi || idu_bundle.is_load || idu_bundle.is_store || idu_bundle.is_jalr):
    alu_result = rs1_data + idu_bundle.imm;

    idu_bundle.is_andi:
    alu_result = rs1_data & idu_bundle.imm;

    idu_bundle.is_and:
    alu_result = rs1_data & rs2_data;

    (idu_bundle.is_auipc || idu_bundle.is_jal):
    alu_result = pc + idu_bundle.imm;

    idu_bundle.is_lui:
    alu_result = idu_bundle.imm;

    idu_bundle.is_sltiu:
    alu_result = (rs1_data < idu_bundle.imm) ? 32'd1 : 32'd0;

    idu_bundle.is_sltu:
    alu_result = (rs1_data < rs2_data) ? 32'd1 : 32'd0;

    idu_bundle.is_slt:
    alu_result = ($signed(rs1_data) < $signed(rs2_data)) ? 32'd1 : 32'd0;

    idu_bundle.is_beq:
    alu_result = (rs1_data == rs2_data) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_bne:
    alu_result = (rs1_data!= rs2_data) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_bgeu:
    alu_result = (rs1_data >= rs2_data) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_blt:
    alu_result = ($signed(rs1_data) < $signed(rs2_data)) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_bltu:
    alu_result = (rs1_data < rs2_data) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_bge:
    alu_result = ($signed(rs1_data) >= $signed(rs2_data)) ? (pc + idu_bundle.imm) : (pc + 4);

    idu_bundle.is_xor:
    alu_result = rs1_data ^ rs2_data;

    idu_bundle.is_xori:
    alu_result = rs1_data ^ idu_bundle.imm;

    idu_bundle.is_or:
    alu_result = rs1_data | rs2_data;

    idu_bundle.is_srai:
    alu_result = $signed(rs1_data) >>> idu_bundle.imm[4:0];

    idu_bundle.is_sra:
    alu_result = $signed(rs1_data) >>> rs2_data[4:0];

    idu_bundle.is_srli:
    alu_result = rs1_data >> idu_bundle.imm[4:0];

    idu_bundle.is_sll:
    alu_result = rs1_data << rs2_data[4:0];

    idu_bundle.is_slli:
    alu_result = rs1_data << idu_bundle.imm[4:0];

    idu_bundle.is_slti:
    alu_result = ($signed(rs1_data) < $signed(idu_bundle.imm)) ? 32'd1 : 32'd0;

    idu_bundle.is_srl:
    alu_result = rs1_data >> rs2_data[4:0];

    idu_bundle.is_ori:
    alu_result = rs1_data | idu_bundle.imm;

    idu_bundle.is_csrrs: begin
    alu_result = CSR_rdata;
    CSR_alu_result = rs1_data | CSR_rdata;
    end

    idu_bundle.is_csrrw: begin
    alu_result = CSR_rdata;
    CSR_alu_result = rs1_data;
    end

    default: begin
    alu_result = 32'h0;
    CSR_alu_result = 32'h0;
    end
  endcase
end
endmodule
