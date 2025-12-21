// 指令取指单元（Instruction Fetch Unit, IFU）
// 功能：在每个时钟周期，根据下一条 PC 地址更新当前 PC，
//       为下一轮指令译码提供取指地址。
// 注意：本设计中，实际的“取指”动作由 C++ 仿真层完成（通过 inst 输入），
//       IFU 仅负责维护和输出当前 PC 值。

module IFU (
  input        clk,        // 时钟信号
  input        rst,        // 复位信号（高电平有效）
  input  [31:0] next_pc,   // 下一条指令的 PC 地址（由写回/控制逻辑生成）

  output [31:0] pc         // 当前指令的 PC 地址（输出给顶层及其他模块）
);

  // 内部寄存器：存储当前 PC
  reg [31:0] pc_reg;

  // 在时钟上升沿或复位时更新 PC
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      // 复位时，PC 初始化为 0x0（从内存起始地址开始执行）
      pc_reg <= 32'h0;
    end else begin
      // 正常工作时，PC 更新为下一条指令地址
      pc_reg <= next_pc;
    end
  end

  // 将内部寄存器输出为模块端口
  assign pc = pc_reg;

endmodule