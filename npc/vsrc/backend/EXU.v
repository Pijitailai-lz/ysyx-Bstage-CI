`include "NPC_defines.v"

module ysyx_25110284_EXU (
  input clk,
  input rst,

  // ID/EX 输入
  input id_to_ex_valid,
  input id_to_ex_bundle_t id_to_ex_bits,

  // EX/LS 输出与反压
  output ex_to_id_stall,
  input ls_to_ex_stall,
  output reg ex_to_ls_valid,
  output var ex_to_ls_bundle_t ex_to_ls_bits,

  // CSR 和异常入口
  input [31:0] CSR_rdata,
  input [31:0] mtvec_data,
  input [31:0] mepc_data,

  // 重定向
  output redirect_valid,
  output [31:0] redirect_target,
  output icache_flush
);

  //ALU 结果
  reg [31:0] CSR_alu_result;
  reg [31:0] alu_result;

  //EX/LS 流水控制
  wire ex_to_ls_free = !ex_to_ls_valid || !ls_to_ex_stall;

  //执行输入
  wire [31:0] pc = id_to_ex_bits.pc;
  wire inst_decode_bundle_t idu_bundle;
  assign idu_bundle = id_to_ex_bits.idu_bundle;
  wire [31:0] rs1_data = id_to_ex_bits.rs1_data;
  wire [31:0] rs2_data = id_to_ex_bits.rs2_data;

  //分支和跳转目标
  wire [31:0] branch_target = pc + idu_bundle.imm;
  wire [31:0] jalr_target = (rs1_data + idu_bundle.imm) & 32'hffff_fffe;
  reg        core_redirect_valid;
  reg [31:0] core_redirect_target;

  //ALU
  always @(*) begin
    alu_result = 32'h0;
    CSR_alu_result = 32'h0;
    core_redirect_valid = 1'b0;
    core_redirect_target = pc + 32'd4;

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
        core_redirect_valid = (rs1_data == rs2_data);
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_bne: begin
        core_redirect_valid = (rs1_data != rs2_data);
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_bgeu: begin
        core_redirect_valid = (rs1_data >= rs2_data);
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_blt: begin
        core_redirect_valid = ($signed(rs1_data) < $signed(rs2_data));
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_bltu: begin
        core_redirect_valid = (rs1_data < rs2_data);
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_bge: begin
        core_redirect_valid = ($signed(rs1_data) >= $signed(rs2_data));
        alu_result = core_redirect_valid ? branch_target : (pc + 32'd4);
        core_redirect_target = branch_target;
      end

      idu_bundle.is_jal: begin
        core_redirect_valid = 1'b1;
        core_redirect_target = branch_target;
        alu_result = branch_target;
      end

      idu_bundle.is_jalr: begin
        core_redirect_valid = 1'b1;
        core_redirect_target = jalr_target;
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

      idu_bundle.is_ecall: begin
        core_redirect_valid = 1'b1;
        core_redirect_target = mtvec_data;
      end

      idu_bundle.is_mret: begin
        core_redirect_valid = 1'b1;
        core_redirect_target = mepc_data;
      end

      default: begin
        alu_result = 32'h0;
        CSR_alu_result = 32'h0;
        core_redirect_valid = 1'b0;
        core_redirect_target = pc + 32'd4;
      end
    endcase
  end

  //重定向
  wire fence_release =
      id_to_ex_valid && idu_bundle.is_fence_i && ex_to_ls_free;

  assign redirect_valid =
      id_to_ex_valid && (core_redirect_valid || fence_release);
  assign redirect_target =
      (id_to_ex_valid && idu_bundle.is_fence_i)
          ? (pc + 32'd4)
          : core_redirect_target;
  assign icache_flush = fence_release;
  wire [31:0] next_pc =
      (id_to_ex_valid && idu_bundle.is_ebreak) ? pc :
      redirect_valid ? redirect_target :
      (pc + 32'd4);

  //EX/ID 反压
  assign ex_to_id_stall = !ex_to_ls_free;

  //EX/LS 流水寄存器
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ex_to_ls_valid <= 1'b0;
      ex_to_ls_bits  <= '0;
    end else if (ex_to_ls_free) begin
      ex_to_ls_valid <= id_to_ex_valid;
      if (id_to_ex_valid) begin
        ex_to_ls_bits.pc             <= pc;
        ex_to_ls_bits.inst           <= id_to_ex_bits.inst;
        ex_to_ls_bits.idu_bundle     <= idu_bundle;
        ex_to_ls_bits.rd             <= id_to_ex_bits.rd;
        ex_to_ls_bits.alu_result     <= alu_result;
        ex_to_ls_bits.store_data     <= rs2_data;
        ex_to_ls_bits.CSR_alu_result <= CSR_alu_result;
        ex_to_ls_bits.next_pc        <= next_pc;
`ifndef YOSYS
        ex_to_ls_bits.fetch_cycle <= id_to_ex_bits.fetch_cycle;
`endif
      end
    end
  end

endmodule
