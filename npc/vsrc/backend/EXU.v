`include "NPC_defines.v"

module ysyx_25110284_EXU (
  input clk,
  input rst,

  // ID/EX 输入
  input id_to_ex_valid,
  input id_to_ex_bundle_t id_to_ex_bits,

  //阻塞IDU
  output ex_to_id_stall,
  //转发给ID
  output [31:0] ex_forward_data,

  //LSU阻塞
  input ls_to_ex_stall,
  //WB提交异常后冲刷年轻指令
  input exception_valid,

  //输出给LSU
  output reg ex_to_ls_valid,
  output var ex_to_ls_bundle_t ex_to_ls_bits,

  // CSR 和异常入口
  input [31:0] CSR_rdata,
  input [31:0] mtvec_data,
  input [31:0] mepc_data,

  //控制流重定向
  output ex_redirect_valid,
  output [31:0] ex_redirect_target,

  //BPU更新
  output        ex_bpu_update_valid,
  output [31:0] ex_bpu_update_pc,
  output [31:0] ex_bpu_update_target,
  output        ex_bpu_update_taken,

  //fence.i冲刷icache
  output fence_icache_flush
);

  //执行输入
  wire [31:0] pc = id_to_ex_bits.pc;
  wire inst_decode_bundle_t idu_bundle;
  assign idu_bundle = id_to_ex_bits.idu_bundle;
  wire [31:0] rs2_data = id_to_ex_bits.rs2_data;

  //ALU结果和指令自身的重定向候选
  wire [31:0] alu_result;
  wire [31:0] CSR_alu_result;
  wire        ex_jump_valid;
  wire [31:0] ex_jump_target;

  ysyx_25110284_ALU alu (
    .id_to_ex_bits(id_to_ex_bits),
    .CSR_rdata(CSR_rdata),
    .mepc_data(mepc_data),
    .alu_result(alu_result),
    .CSR_alu_result(CSR_alu_result),
    .ex_jump_valid(ex_jump_valid),
    .ex_jump_target(ex_jump_target)
  );

  //EX阶段可提供的最终写回结果；load结果此时尚未就绪。
  assign ex_forward_data =
      (idu_bundle.is_jal || idu_bundle.is_jalr)
          ? (id_to_ex_bits.pc + 32'd4)
          : alu_result;

  //EX/LS寄存器可以接收新指令
  wire ex_to_ls_free = !ex_to_ls_valid || !ls_to_ex_stall;
  //当前EX指令具备进入LS的条件
  wire ex_can_issue = id_to_ex_valid && !exception_valid;
  wire ex_to_ls_fire = ex_to_ls_free && ex_can_issue;

  //阻塞IDU
  assign ex_to_id_stall = !ex_to_ls_free;

  //fence.i冲刷icache
  assign fence_icache_flush =
      id_to_ex_valid && idu_bundle.is_fence_i && ex_to_ls_free;

  //可被BPU预测的控制流指令
  wire ex_is_branch = inst_is_branch(idu_bundle);
  wire ex_is_jal = idu_bundle.is_jal;
  wire ex_bpu_predictable = ex_is_branch || ex_is_jal;

  //预测结果正确
  wire ex_bpu_prediction_correct =
      !ex_bpu_predictable ||
      ((id_to_ex_bits.bpu_taken == ex_jump_valid) &&
       (!ex_jump_valid ||
        (id_to_ex_bits.bpu_target == ex_jump_target)));

  //训练BPU
  assign ex_bpu_update_valid =
      ex_to_ls_fire && ex_bpu_predictable && !id_to_ex_bits.exception.valid;
  assign ex_bpu_update_pc = pc;
  assign ex_bpu_update_target = ex_jump_target;
  assign ex_bpu_update_taken =
      ex_is_branch ? id_to_ex_bits.inst[31] : 1'b1;

  //分支重定向
  assign ex_redirect_valid =
      id_to_ex_valid &&
      ((ex_bpu_predictable && !ex_bpu_prediction_correct) ||
       (!ex_bpu_predictable && ex_jump_valid) ||
       fence_icache_flush);
  assign ex_redirect_target =
      idu_bundle.is_fence_i ? (pc + 32'd4) :
      ex_jump_valid          ? ex_jump_target :
                               (pc + 32'd4);

  //仿真环境使用
  wire [31:0] next_pc =
      (id_to_ex_valid && idu_bundle.is_ebreak) ? pc :
      ex_jump_valid ? ex_jump_target :
      (pc + 32'd4);

  //EX/LS 流水寄存器
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ex_to_ls_valid <= 1'b0;
      ex_to_ls_bits  <= '0;
    //发生异常 
    end else if (exception_valid) begin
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
