`include "NPC_defines.v"

module ysyx_25110284_HazardUnit (
  input if_to_id_valid,
  input if_to_id_bundle_t if_to_id_bits,
  input inst_decode_bundle_t idu_bundle,

  input id_to_ex_valid,
  input id_to_ex_bundle_t id_to_ex_bits,
  input ex_to_ls_valid,
  input ex_to_ls_bundle_t ex_to_ls_bits,
  input ls_to_wb_valid,
  input ls_to_wb_bundle_t ls_to_wb_bits,

  input [31:0] rf_rs1_data,
  input [31:0] rf_rs2_data,
  input [31:0] ex_forward_data,
  input [31:0] ls_forward_data,
  input ls_forward_ready,
  input [31:0] wb_forward_data,

  output id_hazard,
  output reg [31:0] id_rs1_data,
  output reg [31:0] id_rs2_data
);

  // 当前位于IF/ID的指令。
  wire [3:0] id_rs1_idx = if_to_id_bits.inst[18:15];
  wire [3:0] id_rs2_idx = if_to_id_bits.inst[23:20];
  wire id_uses_rs1 =
      inst_uses_rs1(idu_bundle) && (id_rs1_idx != 4'd0);
  wire id_uses_rs2 =
      inst_uses_rs2(idu_bundle) && (id_rs2_idx != 4'd0);

  // 后续各级是否存在会写回寄存器的指令。
  wire id_to_ex_writes_rd =
      id_to_ex_valid &&
      !id_to_ex_bits.exception.valid &&
      inst_writes_rd(id_to_ex_bits.idu_bundle) &&
      (id_to_ex_bits.rd[3:0] != 4'd0);
  wire ex_to_ls_writes_rd =
      ex_to_ls_valid &&
      !ex_to_ls_bits.exception.valid &&
      inst_writes_rd(ex_to_ls_bits.idu_bundle) &&
      (ex_to_ls_bits.rd[3:0] != 4'd0);
  wire ls_to_wb_writes_rd =
      ls_to_wb_valid &&
      !ls_to_wb_bits.exception.valid &&
      inst_writes_rd(ls_to_wb_bits.idu_bundle) &&
      (ls_to_wb_bits.rd[3:0] != 4'd0);

  // 分别检查每一级是否产生当前指令需要的寄存器
  //rs1
  wire ex_rs1_match =
      id_uses_rs1 &&
      id_to_ex_writes_rd &&
      (id_to_ex_bits.rd[3:0] == id_rs1_idx);
  wire ls_rs1_match =
      id_uses_rs1 &&
      ex_to_ls_writes_rd &&
      (ex_to_ls_bits.rd[3:0] == id_rs1_idx);
  wire wb_rs1_match =
      id_uses_rs1 &&
      ls_to_wb_writes_rd &&
      (ls_to_wb_bits.rd[3:0] == id_rs1_idx);

  //rs2
  wire ex_rs2_match =
      id_uses_rs2 &&
      id_to_ex_writes_rd &&
      (id_to_ex_bits.rd[3:0] == id_rs2_idx);
  wire ls_rs2_match =
      id_uses_rs2 &&
      ex_to_ls_writes_rd &&
      (ex_to_ls_bits.rd[3:0] == id_rs2_idx);
  wire wb_rs2_match =
      id_uses_rs2 &&
      ls_to_wb_writes_rd &&
      (ls_to_wb_bits.rd[3:0] == id_rs2_idx);

  // 多条指令同时匹配时必须选择最年轻的生产者
  wire [1:0] rs1_operand_sel =
      ex_rs1_match ? `ysyx_25110284_OPERAND_FROM_EX :
      ls_rs1_match ? `ysyx_25110284_OPERAND_FROM_LS :
      wb_rs1_match ? `ysyx_25110284_OPERAND_FROM_WB :
                     `ysyx_25110284_OPERAND_FROM_REG;
  wire [1:0] rs2_operand_sel =
      ex_rs2_match ? `ysyx_25110284_OPERAND_FROM_EX :
      ls_rs2_match ? `ysyx_25110284_OPERAND_FROM_LS :
      wb_rs2_match ? `ysyx_25110284_OPERAND_FROM_WB :
                     `ysyx_25110284_OPERAND_FROM_REG;

  //为当前指令选择最终操作数
  always @(*) begin
    id_rs1_data = rf_rs1_data;
    case (rs1_operand_sel)
      `ysyx_25110284_OPERAND_FROM_EX: id_rs1_data = ex_forward_data;
      `ysyx_25110284_OPERAND_FROM_LS: id_rs1_data = ls_forward_data;
      `ysyx_25110284_OPERAND_FROM_WB: id_rs1_data = wb_forward_data;
      default:         id_rs1_data = rf_rs1_data;
    endcase

    id_rs2_data = rf_rs2_data;
    case (rs2_operand_sel)
      `ysyx_25110284_OPERAND_FROM_EX: id_rs2_data = ex_forward_data;
      `ysyx_25110284_OPERAND_FROM_LS: id_rs2_data = ls_forward_data;
      `ysyx_25110284_OPERAND_FROM_WB: id_rs2_data = wb_forward_data;
      default:         id_rs2_data = rf_rs2_data;
    endcase
  end

  //检查每个操作数是否可以被转发
  wire rs1_from_reg_ready =
      (rs1_operand_sel == `ysyx_25110284_OPERAND_FROM_REG);
  wire rs1_from_ex_ready =
      (rs1_operand_sel == `ysyx_25110284_OPERAND_FROM_EX) &&
      !id_to_ex_bits.idu_bundle.is_load;
  wire rs1_from_ls_ready =
      (rs1_operand_sel == `ysyx_25110284_OPERAND_FROM_LS) && ls_forward_ready;
  wire rs1_from_wb_ready =
      (rs1_operand_sel == `ysyx_25110284_OPERAND_FROM_WB);
  wire rs1_operand_ready =
      rs1_from_reg_ready ||
      rs1_from_ex_ready ||
      rs1_from_ls_ready ||
      rs1_from_wb_ready;

  wire rs2_from_reg_ready =
      (rs2_operand_sel == `ysyx_25110284_OPERAND_FROM_REG);
  wire rs2_from_ex_ready =
      (rs2_operand_sel == `ysyx_25110284_OPERAND_FROM_EX) &&
      !id_to_ex_bits.idu_bundle.is_load;
  wire rs2_from_ls_ready =
      (rs2_operand_sel == `ysyx_25110284_OPERAND_FROM_LS) && ls_forward_ready;
  wire rs2_from_wb_ready =
      (rs2_operand_sel == `ysyx_25110284_OPERAND_FROM_WB);
  wire rs2_operand_ready =
      rs2_from_reg_ready ||
      rs2_from_ex_ready ||
      rs2_from_ls_ready ||
      rs2_from_wb_ready;

  wire data_stall =
      if_to_id_valid && (!rs1_operand_ready || !rs2_operand_ready);

  // CSR指令依赖前面在途CSR指令的执行结果。
  wire csr_hazard =
      if_to_id_valid && inst_is_csr(idu_bundle) &&
      ((id_to_ex_valid && inst_is_csr(id_to_ex_bits.idu_bundle)) ||
       (ex_to_ls_valid && inst_is_csr(ex_to_ls_bits.idu_bundle)) ||
       (ls_to_wb_valid && inst_is_csr(ls_to_wb_bits.idu_bundle)));

  assign id_hazard = data_stall || csr_hazard;

endmodule
