`include "NPC_defines.v"

module ysyx_25110284_ALU (
  input id_to_ex_bundle_t id_to_ex_bits,
  input [31:0] CSR_rdata,
  input [31:0] mepc_data,

  output reg [31:0] alu_result,
  output reg [31:0] CSR_alu_result,
  output reg        ex_redirect_inst_valid,
  output reg [31:0] ex_redirect_inst_target
);

  wire [31:0] pc = id_to_ex_bits.pc;
  wire inst_decode_bundle_t idu_bundle = id_to_ex_bits.idu_bundle;
  wire [31:0] rs1_data = id_to_ex_bits.rs1_data;
  wire [31:0] rs2_data = id_to_ex_bits.rs2_data;

  wire [31:0] branch_jal_target = pc + idu_bundle.imm;
  wire [31:0] jalr_target = (rs1_data + idu_bundle.imm) & 32'hffff_fffe;

  always @(*) begin
    alu_result = 32'h0;
    CSR_alu_result = 32'h0;
    ex_redirect_inst_valid = 1'b0;
    ex_redirect_inst_target = pc + 32'd4;

    case (1'b1)
      (idu_bundle.is_add || idu_bundle.is_sub):
        alu_result = idu_bundle.is_add ? (rs1_data + rs2_data)
                                      : (rs1_data - rs2_data);

      (idu_bundle.is_addi || idu_bundle.is_load ||
       idu_bundle.is_store):
        alu_result = rs1_data + idu_bundle.imm;

      idu_bundle.is_andi:
        alu_result = rs1_data & idu_bundle.imm;

      idu_bundle.is_and:
        alu_result = rs1_data & rs2_data;

      idu_bundle.is_auipc:
        alu_result = pc + idu_bundle.imm;

      idu_bundle.is_lui:
        alu_result = idu_bundle.imm;

      idu_bundle.is_sltiu:
        alu_result = (rs1_data < idu_bundle.imm) ? 32'd1 : 32'd0;

      idu_bundle.is_sltu:
        alu_result = (rs1_data < rs2_data) ? 32'd1 : 32'd0;

      idu_bundle.is_slt:
        alu_result = ($signed(rs1_data) < $signed(rs2_data)) ? 32'd1 : 32'd0;

      idu_bundle.is_beq: begin
        ex_redirect_inst_valid = (rs1_data == rs2_data);
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_bne: begin
        ex_redirect_inst_valid = (rs1_data != rs2_data);
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_bgeu: begin
        ex_redirect_inst_valid = (rs1_data >= rs2_data);
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_blt: begin
        ex_redirect_inst_valid = ($signed(rs1_data) < $signed(rs2_data));
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_bltu: begin
        ex_redirect_inst_valid = (rs1_data < rs2_data);
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_bge: begin
        ex_redirect_inst_valid = ($signed(rs1_data) >= $signed(rs2_data));
        alu_result = ex_redirect_inst_valid ? branch_jal_target : (pc + 32'd4);
        ex_redirect_inst_target = branch_jal_target;
      end

      idu_bundle.is_jal: begin
        ex_redirect_inst_valid = 1'b1;
        ex_redirect_inst_target = branch_jal_target;
        alu_result = branch_jal_target;
      end

      idu_bundle.is_jalr: begin
        ex_redirect_inst_valid = 1'b1;
        ex_redirect_inst_target = jalr_target;
        alu_result = jalr_target;
      end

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

      idu_bundle.is_ecall:
        alu_result = 32'b0;

      idu_bundle.is_mret: begin
        ex_redirect_inst_valid = 1'b1;
        ex_redirect_inst_target = mepc_data;
      end

      default: begin
        alu_result = 32'h0;
        CSR_alu_result = 32'h0;
        ex_redirect_inst_valid = 1'b0;
        ex_redirect_inst_target = pc + 32'd4;
      end
    endcase
  end

endmodule
