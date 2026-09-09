`include "NPC_defines.v"

module top (
  input  clk,
  input  rst,

  output [31:0] pc,
  output [31:0] inst,
  output [31:0] next_pc,

  output        mem_ren,
  output        mem_wen,
  output [31:0] mem_addr,
  output [31:0] mem_wdata,
  output  [3:0] mem_wmask,
  output        inst_valid,
  output        illegal_inst
);

  wire [4:0]  rd , rs1, rs2;
  wire [31:0] rs1_data, rs2_data;
  wire [11:0] CSR_addr;
  wire [31:0] CSR_alu_result ;
  wire [31:0] CSR_rdata, CSR_wdata, mtvec_data, mepc_data;
  wire        CSR_en;
  wire [31:0] alu_result, load_data, write_data;
  wire        write_en;
  wire        lsu_stall;
  wire [31:0] ebreak_code;
  inst_decode_bundle_t idu_bundle;

  assign rs1 = inst[19:15];
  assign rs2 = inst[24:20];
  assign rd = inst[11:7];
  assign CSR_addr = inst[31:20];

  // IFU/LSU 各使用一组主机输出捆和一组从机返回捆。
  axi_m2s_bundle_t ifu_m2s;
  axi_s2m_bundle_t ifu_s2m;
  axi_m2s_bundle_t lsu_m2s;
  axi_s2m_bundle_t lsu_s2m;

  AXI_Interconnect axi_ic (
      .clk(clk),
      .rst(rst),

      .ifu_m2s(ifu_m2s),
      .ifu_s2m(ifu_s2m),
      .lsu_m2s(lsu_m2s),
      .lsu_s2m(lsu_s2m)
  );

  RegisterFile #(.ADDR_WIDTH(5), .DATA_WIDTH(32)) regfile_inst (
      .clk(clk),
      .wen(write_en & inst_valid & ~lsu_stall),
      .waddr(rd),
      .wdata(write_data),
      .raddr1(rs1),
      .raddr2(rs2),
      .rdata1(rs1_data),
      .rdata2(rs2_data),
      .rdata10(ebreak_code)
  );

  CSR csr_inst (
    .clk(clk), .rst(rst), .pc(pc),
    .idu_bundle(idu_bundle),
    .mtvec_data(mtvec_data), .mepc_data(mepc_data),
    .en(CSR_en & inst_valid),
    .addr(CSR_addr), .wdata(CSR_wdata), .rdata(CSR_rdata)
  );

  IFU ifu_inst (
    .clk(clk),
    .rst(rst),
    .lsu_stall(lsu_stall),
    .next_pc(next_pc),

    .axi_m2s(ifu_m2s),
    .axi_s2m(ifu_s2m),

    // 取指结果
    .inst(inst),
    .pc(pc),
    .inst_valid(inst_valid)
  );

  IDU idu_inst (.inst(inst), .idu_bundle(idu_bundle));

  EXU exu_inst (
    .pc(pc), .idu_bundle(idu_bundle),
    .rs1_data(rs1_data), .rs2_data(rs2_data), .CSR_rdata(CSR_rdata),
    .CSR_alu_result(CSR_alu_result), .alu_result(alu_result)
  );

  LSU lsu_inst (
    .clk(clk),
    .rst(rst),
    .idu_bundle(idu_bundle),
    .inst_valid(inst_valid),
    .alu_result(alu_result),
    .rs2_data(rs2_data),

    .axi_m2s(lsu_m2s),
    .axi_s2m(lsu_s2m),

    // 兼容 NPC 监视器的访存观测信号
    .load_data(load_data),
    .mem_ren(mem_ren),
    .mem_wen(mem_wen),
    .mem_addr(mem_addr),
    .mem_wdata(mem_wdata),
    .mem_wmask(mem_wmask),
    .lsu_stall(lsu_stall)
  );

  WBU wbu_inst (
    .clk(clk), .rst(rst), .rd(rd),
    .idu_bundle(idu_bundle), .alu_result(alu_result),
    .load_data(load_data), .current_pc(pc),
    .ebreak_code(ebreak_code), .CSR_alu_result(CSR_alu_result),
    .CSR_en(CSR_en), .CSR_wdata(CSR_wdata),
    .mtvec_data(mtvec_data), .mepc_data(mepc_data),
    .next_pc(next_pc), .write_data(write_data), .write_en(write_en)
  );

  assign illegal_inst = idu_bundle.illegal_inst;

endmodule
