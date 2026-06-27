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

  // ==================== AXI 总线 ====================
  wire o_ifu_arvalid, i_ifu_arready;  wire [31:0] o_ifu_araddr;
  wire i_ifu_rvalid, o_ifu_rready;    wire [31:0] i_ifu_rdata;  wire [1:0] i_ifu_rresp;
  wire o_ifu_awvalid, o_ifu_wvalid, o_ifu_bready;

  wire o_lsu_arvalid, i_lsu_arready;  wire [31:0] o_lsu_araddr;
  wire i_lsu_rvalid, o_lsu_rready;    wire [31:0] i_lsu_rdata;  wire [1:0] i_lsu_rresp;
  wire o_lsu_awvalid, i_lsu_awready;  wire [31:0] o_lsu_awaddr;
  wire o_lsu_wvalid, i_lsu_wready;    wire [31:0] o_lsu_wdata;  wire [3:0] o_lsu_wstrb;
  wire i_lsu_bvalid, o_lsu_bready;    wire [1:0] i_lsu_bresp;

  wire axi_arvalid, axi_arready;  wire [31:0] axi_araddr;
  wire axi_rvalid, axi_rready;    wire [31:0] axi_rdata;   wire [1:0] axi_rresp;
  wire axi_awvalid, axi_awready;  wire [31:0] axi_awaddr;
  wire axi_wvalid, axi_wready;    wire [31:0] axi_wdata;   wire [3:0] axi_wstrb;
  wire axi_bvalid, axi_bready;    wire [1:0] axi_bresp;

  Arbiter arbiter (
      .clk(clk), .rst(rst),
      .i_ifu_arvalid (o_ifu_arvalid), .o_ifu_arready (i_ifu_arready),
      .i_ifu_araddr  (o_ifu_araddr),
      .o_ifu_rvalid  (i_ifu_rvalid),  .i_ifu_rready  (o_ifu_rready),
      .o_ifu_rdata   (i_ifu_rdata),   .o_ifu_rresp   (i_ifu_rresp),
      .i_lsu_arvalid (o_lsu_arvalid), .o_lsu_arready (i_lsu_arready),
      .i_lsu_araddr  (o_lsu_araddr),
      .o_lsu_rvalid  (i_lsu_rvalid),  .i_lsu_rready  (o_lsu_rready),
      .o_lsu_rdata   (i_lsu_rdata),   .o_lsu_rresp   (i_lsu_rresp),
      .i_lsu_awvalid (o_lsu_awvalid), .o_lsu_awready (i_lsu_awready),
      .i_lsu_awaddr  (o_lsu_awaddr),
      .i_lsu_wvalid  (o_lsu_wvalid),  .o_lsu_wready  (i_lsu_wready),
      .i_lsu_wdata   (o_lsu_wdata),   .i_lsu_wstrb   (o_lsu_wstrb),
      .o_lsu_bvalid  (i_lsu_bvalid),  .i_lsu_bready  (o_lsu_bready),
      .o_lsu_bresp   (i_lsu_bresp),
      .o_mem_arvalid (axi_arvalid),    .i_mem_arready (axi_arready),
      .o_mem_araddr  (axi_araddr),
      .i_mem_rvalid  (axi_rvalid),     .o_mem_rready  (axi_rready),
      .i_mem_rdata   (axi_rdata),      .i_mem_rresp   (axi_rresp),
      .o_mem_awvalid (axi_awvalid),    .i_mem_awready (axi_awready),
      .o_mem_awaddr  (axi_awaddr),
      .o_mem_wvalid  (axi_wvalid),     .i_mem_wready  (axi_wready),
      .o_mem_wdata   (axi_wdata),      .o_mem_wstrb   (axi_wstrb),
      .i_mem_bvalid  (axi_bvalid),     .o_mem_bready  (axi_bready),
      .i_mem_bresp   (axi_bresp)
  );

`ifdef YOSYS
  OnChipMem #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) mem (
      .clk(clk), .rst(rst),
      .i_arvalid(axi_arvalid), .o_arready(axi_arready), .i_araddr(axi_araddr),
      .o_rvalid(axi_rvalid),   .i_rready(axi_rready),   .o_rdata(axi_rdata), .o_rresp(axi_rresp),
      .i_awvalid(axi_awvalid), .o_awready(axi_awready), .i_awaddr(axi_awaddr),
      .i_wvalid(axi_wvalid),   .o_wready(axi_wready),   .i_wdata(axi_wdata), .i_wstrb(axi_wstrb),
      .o_bvalid(axi_bvalid),   .i_bready(axi_bready),   .o_bresp(axi_bresp)
  );
`else
  Memory mem (
      .clk(clk), .rst(rst),
      .i_arvalid(axi_arvalid), .o_arready(axi_arready), .i_araddr(axi_araddr),
      .o_rvalid(axi_rvalid),   .i_rready(axi_rready),   .o_rdata(axi_rdata), .o_rresp(axi_rresp),
      .i_awvalid(axi_awvalid), .o_awready(axi_awready), .i_awaddr(axi_awaddr),
      .i_wvalid(axi_wvalid),   .o_wready(axi_wready),   .i_wdata(axi_wdata), .i_wstrb(axi_wstrb),
      .o_bvalid(axi_bvalid),   .i_bready(axi_bready),   .o_bresp(axi_bresp)
  );
`endif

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
    .clk(clk), .rst(rst), .lsu_stall(lsu_stall), .next_pc(next_pc),
    .o_ifu_arvalid (o_ifu_arvalid), .i_ifu_arready (i_ifu_arready),
    .o_ifu_araddr  (o_ifu_araddr),
    .i_ifu_rvalid  (i_ifu_rvalid),  .o_ifu_rready  (o_ifu_rready),
    .i_ifu_rdata   (i_ifu_rdata),   .i_ifu_rresp   (i_ifu_rresp),
    .o_ifu_awvalid (o_ifu_awvalid), .o_ifu_wvalid  (o_ifu_wvalid),
    .o_ifu_bready  (o_ifu_bready),
    .inst(inst), .pc(pc), .inst_valid(inst_valid)
  );

  IDU idu_inst (.inst(inst), .idu_bundle(idu_bundle));

  EXU exu_inst (
    .pc(pc), .idu_bundle(idu_bundle),
    .rs1_data(rs1_data), .rs2_data(rs2_data), .CSR_rdata(CSR_rdata),
    .CSR_alu_result(CSR_alu_result), .alu_result(alu_result)
  );

  LSU lsu_inst (
    .clk(clk), .rst(rst),
    .idu_bundle(idu_bundle), .inst_valid(inst_valid),
    .alu_result(alu_result), .rs2_data(rs2_data),
    .o_lsu_arvalid (o_lsu_arvalid), .i_lsu_arready (i_lsu_arready),
    .o_lsu_araddr  (o_lsu_araddr),
    .i_lsu_rvalid  (i_lsu_rvalid),  .o_lsu_rready  (o_lsu_rready),
    .i_lsu_rdata   (i_lsu_rdata),   .i_lsu_rresp   (i_lsu_rresp),
    .o_lsu_awvalid (o_lsu_awvalid), .i_lsu_awready (i_lsu_awready),
    .o_lsu_awaddr  (o_lsu_awaddr),
    .o_lsu_wvalid  (o_lsu_wvalid),  .i_lsu_wready  (i_lsu_wready),
    .o_lsu_wdata   (o_lsu_wdata),   .o_lsu_wstrb   (o_lsu_wstrb),
    .i_lsu_bvalid  (i_lsu_bvalid),  .o_lsu_bready  (o_lsu_bready),
    .i_lsu_bresp   (i_lsu_bresp),
    .load_data(load_data), .mem_ren(mem_ren), .mem_wen(mem_wen),
    .mem_addr(mem_addr), .mem_wdata(mem_wdata), .mem_wmask(mem_wmask),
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
