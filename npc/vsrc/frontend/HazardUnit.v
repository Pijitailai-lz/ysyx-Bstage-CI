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

  output id_hazard
);

  // 当前位于IF/ID的指令。
  wire [3:0] id_rs1_idx = if_to_id_bits.inst[18:15];
  wire [3:0] id_rs2_idx = if_to_id_bits.inst[23:20];
  wire id_uses_rs1 = ysyx_inst_uses_rs1(idu_bundle);
  wire id_uses_rs2 = ysyx_inst_uses_rs2(idu_bundle);

  // 后续各级是否存在会写回寄存器且目标不为x0的指令。
  wire id_to_ex_writes_rd =
      id_to_ex_valid &&
      ysyx_inst_writes_rd(id_to_ex_bits.idu_bundle) &&
      (id_to_ex_bits.rd[3:0] != 4'd0);
  wire ex_to_ls_writes_rd =
      ex_to_ls_valid &&
      ysyx_inst_writes_rd(ex_to_ls_bits.idu_bundle) &&
      (ex_to_ls_bits.rd[3:0] != 4'd0);
  wire ls_to_wb_writes_rd =
      ls_to_wb_valid &&
      ysyx_inst_writes_rd(ls_to_wb_bits.idu_bundle) &&
      (ls_to_wb_bits.rd[3:0] != 4'd0);

  // 当前ID指令的rs1/rs2是否与任一在途写回目标相同。
  wire rs1_hazard =
      id_uses_rs1 && (id_rs1_idx != 4'd0) &&
      ((id_to_ex_writes_rd  && (id_to_ex_bits.rd[3:0]  == id_rs1_idx)) ||
       (ex_to_ls_writes_rd && (ex_to_ls_bits.rd[3:0] == id_rs1_idx)) ||
       (ls_to_wb_writes_rd && (ls_to_wb_bits.rd[3:0] == id_rs1_idx)));

  wire rs2_hazard =
      id_uses_rs2 && (id_rs2_idx != 4'd0) &&
      ((id_to_ex_writes_rd  && (id_to_ex_bits.rd[3:0]  == id_rs2_idx)) ||
       (ex_to_ls_writes_rd && (ex_to_ls_bits.rd[3:0] == id_rs2_idx)) ||
       (ls_to_wb_writes_rd && (ls_to_wb_bits.rd[3:0] == id_rs2_idx)));

  // 当前不做数据前递，发生RAW冒险时冻结ID。
  wire data_hazard =
      if_to_id_valid && (rs1_hazard || rs2_hazard);

  // CSR指令依赖前面在途CSR指令的执行结果。
  wire csr_hazard =
      if_to_id_valid && ysyx_inst_is_csr(idu_bundle) &&
      ((id_to_ex_valid && ysyx_inst_is_csr(id_to_ex_bits.idu_bundle)) ||
       (ex_to_ls_valid && ysyx_inst_is_csr(ex_to_ls_bits.idu_bundle)) ||
       (ls_to_wb_valid && ysyx_inst_is_csr(ls_to_wb_bits.idu_bundle)));

  assign id_hazard = data_hazard || csr_hazard;

endmodule
