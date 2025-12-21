// 执行单元（Execution Unit, EXU）
// 功能：根据译码阶段产生的控制信号，驱动 ALU 执行相应的运算。
//       本设计中 ALU 仅支持加法操作（包括地址计算和算术加法），
//       不同指令通过复用加法器实现各自功能：
//         - add / addi：寄存器或立即数相加
//         - lui：直接传递 U-type 立即数（已在 IDU 中左移 12 位）
//         - jalr / load / store：计算有效内存地址（rs1 + offset）

module EXU (
  input        is_add,      // 当前指令为 add（R-type 加法）
  input        is_addi,     // 当前指令为 addi（I-type 加法）
  input        is_lui,      // 当前指令为 lui（高位立即数加载）
  input        is_jalr,     // 当前指令为 jalr（跳转地址计算）
  input        is_load,     // 当前指令为加载类（lw / lbu）
  input        is_store,    // 当前指令为存储类（sw / sb）
  input [31:0] rs1_data,    // 寄存器 rs1 的值
  input [31:0] rs2_data,    // 寄存器 rs2 的值
  input [31:0] imm,         // 扩展后的立即数

  output [31:0] alu_result  // ALU 运算结果（可能是计算结果或地址）
);

  // 所有操作均通过加法器实现，不同指令选择不同的操作数：
  assign alu_result =
    is_add   ? (rs1_data + rs2_data) :   // R-type: rd = rs1 + rs2
    is_addi  ? (rs1_data + imm)      :   // I-type: rd = rs1 + imm
    is_lui   ? imm                   :   // U-type: rd = imm（imm 已左移 12 位）
    is_jalr  ? (rs1_data + imm)      :   // I-type: 跳转目标地址 = rs1 + imm
    is_load  ? (rs1_data + imm)      :   // I-type: 加载地址 = rs1 + offset
    is_store ? (rs1_data + imm)      :   // S-type: 存储地址 = rs1 + offset
    0x00000000;                          // 默认行为（安全兜底，通常不会触发）

endmodule