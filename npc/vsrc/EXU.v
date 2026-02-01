//EXU(EXecution Unit): 负责根据控制信号控制ALU, 对数据进行计算
module EXU (
  input [31:0] pc,          // 当前指令的地址 
  input        is_add,      // add（R-type 加法）
  input        is_addi,     // addi（I-type 加法）
  input        is_lui,      // lui（高位立即数加载）
  input        is_jalr,     // jalr（跳转地址计算）
  input        is_load,     // 加载类（lw / lbu / lh ）
  input        is_store,    // 存储类（sw / sb / sh）
  input        is_auipc,    // auipc (add upper immediate to pc)
  input        is_jal,      // jal (jump and link)
  input        is_sub,      // sub (R-type 减法)
  input        is_sltiu,    // sltiu (set less than immediate unsigned)
  input        is_beq,      // beq (branch equal)
  input        is_bne,      // bne (branch not equal)
  input        is_sltu,     // sltu (set less than unsigned)
  input        is_xor,      // xor (R-type 异或)
  input        is_or,       // or (R-type 或)
  input        is_srai,     // srai (shift right arithmatic immediate)
  input        is_andi,     // andi (and immediate)
  input        is_sll,      // sll (shift left logical)
  input        is_and,      // and (R-type 与)
  input        is_xori,     // xori (xor immediate)
  input        is_srli,     // srli (shift right logical immediate)
  input        is_bgeu,     // bgeu (branch greater than or equal unsigned)
  input        is_slli,     // slli (shift left logical immediate)
  input        is_blt,      // blt (branch less than)
  input        is_bltu,     // bltu (branch less than unsigned)
  input        is_bge,      // bge (branch greater than or equal)
  input        is_slt,      // slt (set less than)
  input        is_sra,      // sra (shift right arithmatic)
  input        is_srl,      // srl (shift right logical)
  input        is_ori,      // ori (or immediate)
  input        is_slti,     // slti (set less than immediate)
  input        is_csrrs,    // csrrs (csr read and set)
  input        is_csrrw,    // csrrw (csr read and write)

  input [31:0] CSR_rdata,   // csr 寄存器的值
  input [31:0] rs1_data,    // 寄存器 rs1 的值
  input [31:0] rs2_data,    // 寄存器 rs2 的值
  input [31:0] imm,         // 扩展后的立即数
  
  output reg [31:0] CSR_alu_result,  // csr 寄存器写入数据
  output reg [31:0] alu_result  // 运算结果（计算结果/地址）
);

  always @(*) begin
  case (1'b1)
    (is_add || is_sub):
    alu_result = is_add ? (rs1_data + rs2_data) : (rs1_data - rs2_data);

    (is_addi || is_load || is_store || is_jalr):
    alu_result = rs1_data + imm;

    is_andi:
    alu_result = rs1_data & imm;

    is_and:
    alu_result = rs1_data & rs2_data;

    (is_auipc || is_jal):
    alu_result = pc + imm;

    is_lui:
    alu_result = imm;

    is_sltiu:
    alu_result = (rs1_data < imm) ? 32'd1 : 32'd0;

    is_sltu:
    alu_result = (rs1_data < rs2_data) ? 32'd1 : 32'd0;

    is_slt:
    alu_result = ($signed(rs1_data) < $signed(rs2_data)) ? 32'd1 : 32'd0;

    is_beq:
    alu_result = (rs1_data == rs2_data) ? (pc + imm) : (pc + 4);

    is_bne:
    alu_result = (rs1_data!= rs2_data) ? (pc + imm) : (pc + 4);

    is_bgeu:
    alu_result = (rs1_data >= rs2_data) ? (pc + imm) : (pc + 4);

    is_blt:
    alu_result = ($signed(rs1_data) < $signed(rs2_data)) ? (pc + imm) : (pc + 4);

    is_bltu:
    alu_result = (rs1_data < rs2_data) ? (pc + imm) : (pc + 4);

    is_bge:
    alu_result = ($signed(rs1_data) >= $signed(rs2_data)) ? (pc + imm) : (pc + 4);

    is_xor:
    alu_result = rs1_data ^ rs2_data;

    is_xori:
    alu_result = rs1_data ^ imm;

    is_or:
    alu_result = rs1_data | rs2_data;

    is_srai:
    alu_result = $signed(rs1_data) >>> imm[4:0];

    is_sra:
    alu_result = $signed(rs1_data) >>> rs2_data[4:0];

    is_srli:
    alu_result = rs1_data >> imm[4:0];

    is_sll:
    alu_result = rs1_data << rs2_data[4:0];

    is_slli:
    alu_result = rs1_data << imm[4:0];

    is_slti:
    alu_result = ($signed(rs1_data) < $signed(imm)) ? 32'd1 : 32'd0;

    is_srl:
    alu_result = rs1_data >> rs2_data[4:0];

    is_ori:
    alu_result = rs1_data | imm;

    is_csrrs: begin
    alu_result = CSR_rdata;
    CSR_alu_result = rs1_data | CSR_rdata;
    end

    is_csrrw: begin
    alu_result = CSR_rdata;
    CSR_alu_result = rs1_data;
    end

    default:
    alu_result = 32'h0;
  endcase
end
endmodule
