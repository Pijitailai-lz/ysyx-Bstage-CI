`include "NPC_defines.v"

module ysyx_25110284_ALU (
  input id_to_ex_bundle_t id_to_ex_bits,
  input [31:0] CSR_rdata,
  input [31:0] mepc_data,

  output reg [31:0] alu_result,
  output reg [31:0] CSR_alu_result,
  output reg        ex_jump_valid,
  output reg [31:0] ex_jump_target
);

  wire [31:0] pc = id_to_ex_bits.pc;
  wire inst_decode_bundle_t idu_bundle = id_to_ex_bits.idu_bundle;
  wire [31:0] rs1_data = id_to_ex_bits.rs1_data;
  wire [31:0] rs2_data = id_to_ex_bits.rs2_data;

  wire [31:0] branch_jal_target = pc + idu_bundle.imm;
  wire [31:0] jalr_target =
      (rs1_data + idu_bundle.imm) & 32'hffff_fffe;

  always @(*) begin
    alu_result = 32'h0;
    CSR_alu_result = 32'h0;
    ex_jump_valid = 1'b0;
    ex_jump_target = pc + 32'd4;

    case (1'b1)
      // ---------------------------------------------------------- 算术 ---
      // add：通用寄存器加法
      idu_bundle.is_add:
        alu_result = rs1_data + rs2_data;

      // sub：通用寄存器减法
      idu_bundle.is_sub:
        alu_result = rs1_data - rs2_data;

      // addi：立即数加法
      idu_bundle.is_addi:
        alu_result = rs1_data + idu_bundle.imm;

      // load：计算访存有效地址
      idu_bundle.is_load:
        alu_result = rs1_data + idu_bundle.imm;

      // store：计算访存有效地址
      idu_bundle.is_store:
        alu_result = rs1_data + idu_bundle.imm;

      // auipc：当前 PC 加高位立即数
      idu_bundle.is_auipc:
        alu_result = pc + idu_bundle.imm;

      // lui：将高位立即数写入目标寄存器
      idu_bundle.is_lui:
        alu_result = idu_bundle.imm;

      // ---------------------------------------------------------- 逻辑 ---
      // andi：寄存器与立即数按位与
      idu_bundle.is_andi:
        alu_result = rs1_data & idu_bundle.imm;

      // and：两个寄存器按位与
      idu_bundle.is_and:
        alu_result = rs1_data & rs2_data;

      // xori：寄存器与立即数按位异或
      idu_bundle.is_xori:
        alu_result = rs1_data ^ idu_bundle.imm;

      // xor：两个寄存器按位异或
      idu_bundle.is_xor:
        alu_result = rs1_data ^ rs2_data;

      // ori：寄存器与立即数按位或
      idu_bundle.is_ori:
        alu_result = rs1_data | idu_bundle.imm;

      // or：两个寄存器按位或
      idu_bundle.is_or:
        alu_result = rs1_data | rs2_data;

      // ------------------------------------------------ 无符号比较 ---
      // sltiu：寄存器与立即数的无符号小于比较
      idu_bundle.is_sltiu:
        alu_result = (rs1_data < idu_bundle.imm) ? 32'd1 : 32'd0;

      // sltu：两个寄存器的无符号小于比较
      idu_bundle.is_sltu:
        alu_result = (rs1_data < rs2_data) ? 32'd1 : 32'd0;

      // -------------------------------------------------- 有符号比较 ---
      // slt：两个寄存器的有符号小于比较
      idu_bundle.is_slt:
        alu_result = ($signed(rs1_data) < $signed(rs2_data))
                   ? 32'd1 : 32'd0;

      // slti：寄存器与立即数的有符号小于比较
      idu_bundle.is_slti:
        alu_result = ($signed(rs1_data) < $signed(idu_bundle.imm))
                   ? 32'd1 : 32'd0;

      // ---------------------------------------------------------- 移位 ---
      // sll：寄存器逻辑左移，移位量取 rs2[4:0]
      idu_bundle.is_sll:
        alu_result = rs1_data << rs2_data[4:0];

      // slli：立即数逻辑左移，移位量取 imm[4:0]
      idu_bundle.is_slli:
        alu_result = rs1_data << idu_bundle.imm[4:0];

      // srl：寄存器逻辑右移，移位量取 rs2[4:0]
      idu_bundle.is_srl:
        alu_result = rs1_data >> rs2_data[4:0];

      // srli：立即数逻辑右移，移位量取 imm[4:0]
      idu_bundle.is_srli:
        alu_result = rs1_data >> idu_bundle.imm[4:0];

      // sra：寄存器算术右移，移位量取 rs2[4:0]
      idu_bundle.is_sra:
        alu_result = $signed(rs1_data) >>> rs2_data[4:0];

      // srai：立即数算术右移，移位量取 imm[4:0]
      idu_bundle.is_srai:
        alu_result = $signed(rs1_data) >>> idu_bundle.imm[4:0];

      // ---------------------------------------------------------- 分支 ---
      // beq：两个寄存器相等时跳转
      idu_bundle.is_beq: begin
        ex_jump_valid = (rs1_data == rs2_data);
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // bne：两个寄存器不相等时跳转
      idu_bundle.is_bne: begin
        ex_jump_valid = (rs1_data != rs2_data);
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // bgeu：无符号大于等于时跳转
      idu_bundle.is_bgeu: begin
        ex_jump_valid = (rs1_data >= rs2_data);
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // blt：有符号小于时跳转
      idu_bundle.is_blt: begin
        ex_jump_valid = ($signed(rs1_data) < $signed(rs2_data));
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // bltu：无符号小于时跳转
      idu_bundle.is_bltu: begin
        ex_jump_valid = (rs1_data < rs2_data);
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // bge：有符号大于等于时跳转
      idu_bundle.is_bge: begin
        ex_jump_valid = ($signed(rs1_data) >= $signed(rs2_data));
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
        ex_jump_target = branch_jal_target;
      end

      // ---------------------------------------------------------- 跳转 ---
      // jal：PC 相对立即数跳转
      idu_bundle.is_jal: begin
        ex_jump_valid = 1'b1;
        ex_jump_target = branch_jal_target;
        alu_result = branch_jal_target;
      end

      // jalr：寄存器基址加立即数跳转，目标最低位清零
      idu_bundle.is_jalr: begin
        ex_jump_valid = 1'b1;
        ex_jump_target = jalr_target;
        alu_result = jalr_target;
      end

      // ----------------------------------------------------- CSR/系统 ---
      // csrrs：读取 CSR，并按 rs1 置位
      idu_bundle.is_csrrs: begin
        alu_result = CSR_rdata;
        CSR_alu_result = rs1_data | CSR_rdata;
      end

      // csrrw：读取旧 CSR，并写入 rs1
      idu_bundle.is_csrrw: begin
        alu_result = CSR_rdata;
        CSR_alu_result = rs1_data;
      end

      // ecall：环境调用，算术结果置零
      idu_bundle.is_ecall:
        alu_result = 32'b0;

      // mret：从机器异常返回，跳转到 mepc
      idu_bundle.is_mret: begin
        ex_jump_valid = 1'b1;
        ex_jump_target = mepc_data;
      end

      default: begin
        alu_result = 32'h0;
        CSR_alu_result = 32'h0;
        ex_jump_valid = 1'b0;
        ex_jump_target = pc + 32'd4;
      end
    endcase
  end

endmodule
