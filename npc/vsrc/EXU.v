//EXU(EXecution Unit): 负责根据控制信号控制ALU, 对数据进行计算
module EXU (
  input [31:0] pc,          // 当前指令的地址 
  input        is_add,      // add（R-type 加法）
  input        is_addi,     // addi（I-type 加法）
  input        is_lui,      // lui（高位立即数加载）
  input        is_jalr,     // jalr（跳转地址计算）
  input        is_load,     // 加载类（lw / lbu）
  input        is_store,    // 存储类（sw / sb）
  input        is_auipc,    // auipc (add upper immediate to pc)
  input        is_jal,      // jal (jump and link)
  input        is_sub,      // sub (R-type 减法)
  input        is_sltiu,    // sltiu (set less than immediate unsigned)
  input [31:0] rs1_data,    // 寄存器 rs1 的值
  input [31:0] rs2_data,    // 寄存器 rs2 的值
  input [31:0] imm,         // 扩展后的立即数

  output [31:0] alu_result  // 运算结果（计算结果/地址）
);

  assign alu_result =
    is_add   ? (rs1_data + rs2_data) :   // R-type: rd = rs1 + rs2
    is_sub   ? (rs1_data - rs2_data) :   // R-type: rd = rs1 - rs2
    is_addi  ? (rs1_data + imm)      :   // I-type: rd = rs1 + imm
    is_lui   ? imm                   :   // U-type: rd = imm
    is_auipc ? (pc + imm)            :   // U-type: rd = pc + imm
    is_jalr  ? (rs1_data + imm)      :   // I-type: 跳转目标地址 = rs1 + imm]
    is_jal   ? (pc + imm)            :   // J-type: 跳转目标地址 = pc + imm
    is_load  ? (rs1_data + imm)      :   // I-type: 加载地址 = rs1 + offset
    is_store ? (rs1_data + imm)      :   // S-type: 存储地址 = rs1 + offset
    is_sltiu ? ((rs1_data < imm) ? 32'd1 : 32'd0) : // I-type: rd = (rs1 < imm) ? 1 : 0
    32'h0;
endmodule
