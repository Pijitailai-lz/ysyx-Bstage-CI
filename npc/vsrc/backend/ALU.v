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

  //使用立即数作为第二个操作数的指令
  wire use_immediate_operand =
      idu_bundle.is_addi  ||
      idu_bundle.is_andi  ||
      idu_bundle.is_ori   ||
      idu_bundle.is_xori  ||
      idu_bundle.is_slti  ||
      idu_bundle.is_sltiu ||
      idu_bundle.is_slli  ||
      idu_bundle.is_srli  ||
      idu_bundle.is_srai  ||
      idu_bundle.is_load  ||
      idu_bundle.is_store ||
      idu_bundle.is_lui   ||
      idu_bundle.is_auipc ||
      idu_bundle.is_jal   ||
      idu_bundle.is_jalr;

  //使用rs2作为第二个操作数的指令
  wire use_register_operand =
      idu_bundle.is_add   ||
      idu_bundle.is_sub   ||
      idu_bundle.is_and   ||
      idu_bundle.is_or    ||
      idu_bundle.is_xor   ||
      idu_bundle.is_sll   ||
      idu_bundle.is_srl   ||
      idu_bundle.is_sra   ||
      idu_bundle.is_slt   ||
      idu_bundle.is_sltu  ||
      idu_bundle.is_beq   ||
      idu_bundle.is_bne   ||
      idu_bundle.is_bgeu  ||
      idu_bundle.is_blt   ||
      idu_bundle.is_bltu  ||
      idu_bundle.is_bge;

  //不使用通用operand的指令
  wire use_no_operand =
      idu_bundle.is_csrrs  ||
      idu_bundle.is_csrrw  ||
      idu_bundle.is_ecall  ||
      idu_bundle.is_mret   ||
      idu_bundle.is_fence_i ||
      idu_bundle.is_ebreak ||
      idu_bundle.illegal_inst;

  //第二操作数选择
  wire [31:0] operand =
      use_no_operand        ? 32'b0 :
      use_immediate_operand ? idu_bundle.imm :
      use_register_operand  ? rs2_data :
                              32'b0;

  wire [31:0] pc_plus_imm = pc + idu_bundle.imm;
  wire [31:0] rs1_plus_operand = rs1_data + operand;

  //分支指令与无条件跳转的目标地址 
  wire [31:0] branch_jal_target = pc_plus_imm;

  //寄存器跳转的目标地址
  wire [31:0] jalr_target = rs1_plus_operand & 32'hffff_fffe;

  //移位量
  wire [4:0] shift_count = operand[4:0];

  //逻辑右移
  wire [31:0] logical_right_shift_result =
      rs1_data >> shift_count;

  //算术右移
  wire [31:0] arithmetic_right_shift_result =
      $signed(rs1_data) >>> shift_count;

  //左移 sll slli
  wire [31:0] left_shift_result = rs1_data << shift_count;


  //无符号比较
  wire compare_unsigned = rs1_data < operand;

  //有符号比较
  wire compare_signed = $signed(rs1_data) <= $signed(operand);

  //比较相等
  wire compare_equal = rs1_data == operand;

  //是分支指令
  wire is_branch =
      (idu_bundle.is_beq  && compare_equal)       ||
      (idu_bundle.is_bne  && !compare_equal)      ||
      (idu_bundle.is_bgeu && !compare_unsigned)   ||
      (idu_bundle.is_blt  && compare_signed)      ||
      (idu_bundle.is_bltu && compare_unsigned)    ||
      (idu_bundle.is_bge  && !compare_signed);

  always @(*) begin
    alu_result = 32'h0;
    CSR_alu_result = 32'h0;
    ex_jump_valid = 1'b0;
    ex_jump_target = pc + 32'd4;

    case (1'b1)
      //加法
      idu_bundle.is_add:
        alu_result = rs1_plus_operand;

      //减法
      idu_bundle.is_sub:
        alu_result = rs1_data - operand;

      //立即数加法和load/store指令
      (idu_bundle.is_addi || idu_bundle.is_load ||
       idu_bundle.is_store):
        alu_result = rs1_plus_operand;

      //位与
      (idu_bundle.is_and || idu_bundle.is_andi):
        alu_result = rs1_data & operand;
      
      //位异或
      (idu_bundle.is_xor || idu_bundle.is_xori):
        alu_result = rs1_data ^ operand;

      //位或
      (idu_bundle.is_or || idu_bundle.is_ori):
        alu_result = rs1_data | operand;

      //将pc加上立即数，写入rd
      idu_bundle.is_auipc:
        alu_result = pc_plus_imm;

      //将立即数写入rd
      idu_bundle.is_lui:
        alu_result = operand;

      //无符号比较
      (idu_bundle.is_sltu || idu_bundle.is_sltiu):
        alu_result = {31'b0, compare_unsigned};

      //有符号比较
      (idu_bundle.is_slt || idu_bundle.is_slti):
        alu_result = {31'b0, compare_signed};

      //分支指令
      (idu_bundle.is_beq || idu_bundle.is_bne ||
       idu_bundle.is_bgeu || idu_bundle.is_blt ||
       idu_bundle.is_bltu || idu_bundle.is_bge): begin
        ex_jump_valid = is_branch;
        ex_jump_target = branch_jal_target;
        alu_result = ex_jump_valid ? branch_jal_target : (pc + 32'd4);
      end

      //无条件跳转
      idu_bundle.is_jal: begin
        ex_jump_valid = 1'b1;
        ex_jump_target = branch_jal_target;
        alu_result = branch_jal_target;
      end

      //寄存器间接跳转
      idu_bundle.is_jalr: begin
        ex_jump_valid = 1'b1;
        ex_jump_target = jalr_target;
        alu_result = jalr_target;
      end
      
      //逻辑右移
      (idu_bundle.is_srl || idu_bundle.is_srli):
        alu_result = logical_right_shift_result;
      
      //算术右移
      (idu_bundle.is_sra || idu_bundle.is_srai):
        alu_result = arithmetic_right_shift_result;

      //左移
      (idu_bundle.is_sll || idu_bundle.is_slli):
        alu_result = left_shift_result;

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
