`include "NPC_defines.v"

module ysyx_25110284_EXU (
  input clk,
  input rst,

  // ID/EX 输入
  input id_to_ex_valid,
  input id_to_ex_bundle_t id_to_ex_bits,

  //阻塞IDU
  output ex_to_id_stall,

  //LSU阻塞
  input ls_to_ex_stall,
  //WB提交异常后冲刷年轻指令
  input exception_flush,

  //输出给LSU
  output reg ex_to_ls_valid,
  output var ex_to_ls_bundle_t ex_to_ls_bits,

  // CSR 和异常入口
  input [31:0] CSR_rdata,
  input [31:0] mtvec_data,
  input [31:0] mepc_data,

  //分支重定向
  output ex_redirect_valid,
  output [31:0] ex_redirect_target,

  //fence.i冲刷icache
  output fence_icache_flush
);

  //执行输入
  wire [31:0] pc = id_to_ex_bits.pc;
  wire inst_decode_bundle_t idu_bundle;
  assign idu_bundle = id_to_ex_bits.idu_bundle;
  wire [31:0] rs1_data = id_to_ex_bits.rs1_data;
  wire [31:0] rs2_data = id_to_ex_bits.rs2_data;

  //ALU 结果
  reg [31:0] CSR_alu_result;
  reg [31:0] alu_result;

  //分支和跳转目标
  wire [31:0] branch_jal_target = pc + idu_bundle.imm;
  wire [31:0] jalr_target = (rs1_data + idu_bundle.imm) & 32'hffff_fffe;
  reg        ex_redirect_inst_valid;
  reg [31:0] ex_redirect_inst_target;

  //ALU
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

  //EX/LS寄存器可以接收新指令
  wire ex_to_ls_free = !ex_to_ls_valid || !ls_to_ex_stall;
  //当前EX指令具备进入LS的条件
  wire ex_can_issue = id_to_ex_valid && !exception_flush;
  wire ex_to_ls_fire = ex_to_ls_free && ex_can_issue;

  //阻塞IDU
  assign ex_to_id_stall = !ex_to_ls_free;

  //fence.i冲刷icache
  assign fence_icache_flush =
      id_to_ex_valid && idu_bundle.is_fence_i && ex_to_ls_free;

  //分支重定向
  assign ex_redirect_valid =
      id_to_ex_valid && (ex_redirect_inst_valid || fence_icache_flush);
  assign ex_redirect_target =
      (id_to_ex_valid && idu_bundle.is_fence_i)
          ? (pc + 32'd4)
          : ex_redirect_inst_target;

  //仿真环境使用
  wire [31:0] next_pc =
      (id_to_ex_valid && idu_bundle.is_ebreak) ? pc :
      ex_redirect_valid ? ex_redirect_target :
      (pc + 32'd4);

  //EX/LS 流水寄存器
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ex_to_ls_valid <= 1'b0;
      ex_to_ls_bits  <= '0;
    end else if (exception_flush) begin
      ex_to_ls_valid <= 1'b0;
    end else if (ex_to_ls_free) begin
      ex_to_ls_valid <= ex_can_issue;
      if (ex_to_ls_fire) begin
        ex_to_ls_bits.pc             <= pc;
        ex_to_ls_bits.inst           <= id_to_ex_bits.inst;
        ex_to_ls_bits.idu_bundle     <= idu_bundle;
        ex_to_ls_bits.rd             <= id_to_ex_bits.rd;
        ex_to_ls_bits.alu_result     <= alu_result;
        ex_to_ls_bits.store_data     <= rs2_data;
        ex_to_ls_bits.CSR_alu_result <= CSR_alu_result;
        ex_to_ls_bits.next_pc        <= next_pc;
        ex_to_ls_bits.exception      <= id_to_ex_bits.exception;
`ifndef YOSYS
        ex_to_ls_bits.fetch_cycle <= id_to_ex_bits.fetch_cycle;
`endif
      end
    end
  end

endmodule
