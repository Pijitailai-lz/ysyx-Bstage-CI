`include "NPC_defines.v"

module ysyx_25110284_WBU (
  input clk,
  input rst,

  //LS输入
  input ls_to_wb_valid,
  input ls_to_wb_bundle_t ls_to_wb_bits,

  //仿真
`ifndef YOSYS
  input [31:0] ebreak_code,
  input [31:0] mtvec,
`endif

  //写回结果
  output reg [31:0] write_data,
  output [31:0] CSR_wdata,
  output        write_en,
  output        csr_write_en,

  //WB级提交的精确异常
  output        exception_valid,
  output [3:0]  exception_cause,
  output [31:0] exception_pc
);
`ifndef YOSYS
  import "DPI-C" function void notify_ebreak(input int ebreak_code, input int pc);
`endif

  //写回数据选择
  always @(*) begin
    if (ls_to_wb_bits.idu_bundle.is_jal || ls_to_wb_bits.idu_bundle.is_jalr)
      write_data = ls_to_wb_bits.pc + 32'd4;
    else if (ls_to_wb_bits.idu_bundle.is_load)
      write_data = ls_to_wb_bits.load_data;
    else
      write_data = ls_to_wb_bits.alu_result;
  end
  
  //WB始终可以接收；LS/WB中存在有效指令时执行写回
  wire wb_free = 1'b1;
  wire wb_can_issue = ls_to_wb_valid;
  wire wb_fire = wb_free && wb_can_issue;

  //确认指令异常
  assign exception_valid =
      wb_fire && ls_to_wb_bits.exception.valid;
  assign exception_cause = ls_to_wb_bits.exception.cause;
  assign exception_pc = ls_to_wb_bits.pc;

  //通用寄存器写使能
  assign write_en = wb_fire && !exception_valid &&
     (ls_to_wb_bits.idu_bundle.is_add  ||
      ls_to_wb_bits.idu_bundle.is_addi ||
      ls_to_wb_bits.idu_bundle.is_lui  ||
      ls_to_wb_bits.idu_bundle.is_load ||
      ls_to_wb_bits.idu_bundle.is_jalr ||
      ls_to_wb_bits.idu_bundle.is_auipc||
      ls_to_wb_bits.idu_bundle.is_jal  ||
      ls_to_wb_bits.idu_bundle.is_sub  ||
      ls_to_wb_bits.idu_bundle.is_sltiu||
      ls_to_wb_bits.idu_bundle.is_sltu ||
      ls_to_wb_bits.idu_bundle.is_xor  ||
      ls_to_wb_bits.idu_bundle.is_or   ||
      ls_to_wb_bits.idu_bundle.is_srai ||
      ls_to_wb_bits.idu_bundle.is_andi ||
      ls_to_wb_bits.idu_bundle.is_sll  ||
      ls_to_wb_bits.idu_bundle.is_and  ||
      ls_to_wb_bits.idu_bundle.is_xori ||
      ls_to_wb_bits.idu_bundle.is_srli ||
      ls_to_wb_bits.idu_bundle.is_slli ||
      ls_to_wb_bits.idu_bundle.is_slt  ||
      ls_to_wb_bits.idu_bundle.is_sra  ||
      ls_to_wb_bits.idu_bundle.is_srl  ||
      ls_to_wb_bits.idu_bundle.is_ori  ||
      ls_to_wb_bits.idu_bundle.is_slti ||
      ls_to_wb_bits.idu_bundle.is_csrrs||
      ls_to_wb_bits.idu_bundle.is_csrrw);

  //CSR 写回
  assign CSR_wdata = ls_to_wb_bits.CSR_alu_result;
  assign csr_write_en =
      !exception_valid &&
      (ls_to_wb_bits.idu_bundle.is_csrrw ||
       (ls_to_wb_bits.idu_bundle.is_csrrs &&
        (ls_to_wb_bits.inst[19:15] != 5'd0)));

`ifndef YOSYS
  //仿真结束
  always @(posedge clk) begin
    if (!rst && wb_fire && ls_to_wb_bits.idu_bundle.is_ebreak &&
        (mtvec == 32'b0))
      notify_ebreak(ebreak_code, ls_to_wb_bits.pc);
  end
`endif

endmodule
