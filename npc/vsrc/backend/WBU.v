`include "NPC_defines.v"

module ysyx_25110284_WBU (
  input clk,
  input rst,

  //LS输入
  input ls_to_wb_valid,
  input ls_to_wb_bundle_t ls_to_wb_bits,

  //仿真
`ifndef YOSYS
`ifndef IVERILOG
  input [31:0] ebreak_code,
  input [31:0] mtvec,
`endif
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
`ifndef IVERILOG
  import "DPI-C" function void notify_ebreak(input int ebreak_code, input int pc);
`endif
`endif

  wire [5:0] op = ls_to_wb_bits.idu_bundle.op;
  wire is_load =
      op == `YSYX_OP_LB || op == `YSYX_OP_LH || op == `YSYX_OP_LW ||
      op == `YSYX_OP_LBU || op == `YSYX_OP_LHU;
  wire writes_rd =
      op == `YSYX_OP_LB || op == `YSYX_OP_LH || op == `YSYX_OP_LW ||
      op == `YSYX_OP_LBU || op == `YSYX_OP_LHU ||
      op == `YSYX_OP_ADD || op == `YSYX_OP_SUB || op == `YSYX_OP_SLL ||
      op == `YSYX_OP_SLT || op == `YSYX_OP_SLTU || op == `YSYX_OP_XOR ||
      op == `YSYX_OP_SRL || op == `YSYX_OP_SRA || op == `YSYX_OP_OR ||
      op == `YSYX_OP_AND || op == `YSYX_OP_ADDI || op == `YSYX_OP_SLLI ||
      op == `YSYX_OP_SLTI || op == `YSYX_OP_SLTIU ||
      op == `YSYX_OP_XORI || op == `YSYX_OP_SRLI ||
      op == `YSYX_OP_SRAI || op == `YSYX_OP_ORI ||
      op == `YSYX_OP_ANDI || op == `YSYX_OP_LUI ||
      op == `YSYX_OP_AUIPC || op == `YSYX_OP_JAL ||
      op == `YSYX_OP_JALR || op == `YSYX_OP_CSRRS ||
      op == `YSYX_OP_CSRRW;

  //写回数据选择
  always @(*) begin
    if (op == `YSYX_OP_JAL || op == `YSYX_OP_JALR)
      write_data = ls_to_wb_bits.pc + 32'd4;
    else if (is_load)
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
      writes_rd;

  //CSR 写回
  assign CSR_wdata = ls_to_wb_bits.CSR_alu_result;
  assign csr_write_en =
      !exception_valid &&
      (op == `YSYX_OP_CSRRW ||
       (op == `YSYX_OP_CSRRS &&
        (ls_to_wb_bits.inst[19:15] != 5'd0)));

`ifndef YOSYS
`ifndef IVERILOG
  //仿真结束
  always @(posedge clk or posedge rst) begin
    if (!rst && wb_fire && (op == `YSYX_OP_EBREAK) &&
        (mtvec == 32'b0))
      notify_ebreak(ebreak_code, ls_to_wb_bits.pc);
  end
`endif
`endif

endmodule
