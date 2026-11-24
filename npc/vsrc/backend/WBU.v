`include "NPC_defines.v"

module ysyx_25110284_WBU (
  input        clk,
  input        rst,
  input        wb_valid,
  input mem_to_wb_bundle_t wb_bits,
`ifndef YOSYS
  input [31:0] ebreak_code,
`endif

  output reg [31:0] write_data,
  output [31:0] CSR_wdata,
  output        write_en,
  output        CSR_en
);
`ifndef YOSYS
  import "DPI-C" function void notify_ebreak(input int ebreak_code, input int pc);
`endif

  always @(*) begin
    if (wb_bits.idu_bundle.is_jal || wb_bits.idu_bundle.is_jalr)
      write_data = wb_bits.pc + 32'd4;
    else if (wb_bits.idu_bundle.is_load)
      write_data = wb_bits.load_data;
    else
      write_data = wb_bits.alu_result;
  end

  assign write_en =
      wb_bits.idu_bundle.is_add ||
      wb_bits.idu_bundle.is_addi ||
      wb_bits.idu_bundle.is_lui ||
      wb_bits.idu_bundle.is_load ||
      wb_bits.idu_bundle.is_jalr ||
      wb_bits.idu_bundle.is_auipc ||
      wb_bits.idu_bundle.is_jal ||
      wb_bits.idu_bundle.is_sub ||
      wb_bits.idu_bundle.is_sltiu ||
      wb_bits.idu_bundle.is_sltu ||
      wb_bits.idu_bundle.is_xor ||
      wb_bits.idu_bundle.is_or ||
      wb_bits.idu_bundle.is_srai ||
      wb_bits.idu_bundle.is_andi ||
      wb_bits.idu_bundle.is_sll ||
      wb_bits.idu_bundle.is_and ||
      wb_bits.idu_bundle.is_xori ||
      wb_bits.idu_bundle.is_srli ||
      wb_bits.idu_bundle.is_slli ||
      wb_bits.idu_bundle.is_slt ||
      wb_bits.idu_bundle.is_sra ||
      wb_bits.idu_bundle.is_srl ||
      wb_bits.idu_bundle.is_ori ||
      wb_bits.idu_bundle.is_slti ||
      wb_bits.idu_bundle.is_csrrs ||
      wb_bits.idu_bundle.is_csrrw;

  assign CSR_wdata = wb_bits.CSR_alu_result;
  assign CSR_en = ysyx_inst_is_csr(wb_bits.idu_bundle);

`ifndef YOSYS
  always @(posedge clk) begin
    if (!rst && wb_valid && wb_bits.idu_bundle.is_ebreak)
      notify_ebreak(ebreak_code, wb_bits.pc);
  end
`endif

endmodule
