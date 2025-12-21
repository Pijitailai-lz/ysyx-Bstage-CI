// 写回单元（Write-Back Unit, WBU）

module WBU (
  input        clk,
  input        rst,
  input [4:0]  rd,             // 目标寄存器编号

  // 指令类型控制信号
  input        is_add,
  input        is_addi,
  input        is_lui,
  input        is_load,
  input        is_jalr,

  input [31:0] alu_result,     // ALU 结果（用于 add/addi/lui/load/store 地址）
  input [31:0] load_data,      // 从内存加载的数据
  input [31:0] current_pc,     // 当前指令的 PC（用于计算返回地址）

  output [31:0] next_pc,       // 下一条 PC
  output [31:0] write_data,    // 要写入寄存器堆的数据
  output        write_en       // 寄存器写使能
);

  // -------------------------------
  // 写回数据选择逻辑
  // -------------------------------
  // - jalr: 写回返回地址 = current_pc + 4
  // - load: 写回从内存读取的数据
  // - 其他（add/addi/lui）: 写回 ALU 结果
  assign write_data =
      is_jalr ? (current_pc + 4) :
      is_load ? load_data        :
                alu_result;

  // -------------------------------
  // 寄存器写使能：仅当 rd ≠ x0 且指令需要写回
  // -------------------------------
  // 注意：x0 的编号是 5'b00000，判断低 4 位非零即可（因只用 x0~x15）
  assign write_en = (rd[3:0] != 4'd0) && 
                    (is_add || is_addi || is_lui || is_load || is_jalr);

  // -------------------------------
  // 下一条 PC 计算
  // -------------------------------
  // jalr: 跳转到 (rs1 + imm) 并清零最低位（强制偶地址对齐）
  // 其他：顺序执行 PC + 4

  assign next_pc = is_jalr ? (alu_result & 32'hfffffffe) : (current_pc + 4);

endmodule