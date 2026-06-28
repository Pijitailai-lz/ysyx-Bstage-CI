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

  wire uart_arvalid, uart_arready;  wire [31:0] uart_araddr;
  wire uart_rvalid, uart_rready;    wire [31:0] uart_rdata;   wire [1:0] uart_rresp;
  wire uart_awvalid, uart_awready;  wire [31:0] uart_awaddr;
  wire uart_wvalid, uart_wready;    wire [31:0] uart_wdata;   wire [3:0] uart_wstrb;
  wire uart_bvalid, uart_bready;    wire [1:0] uart_bresp;

  wire clint_arvalid, clint_arready;  wire [31:0] clint_araddr;
  wire clint_rvalid, clint_rready;    wire [31:0] clint_rdata;   wire [1:0] clint_rresp;
  wire clint_awvalid, clint_awready;  wire [31:0] clint_awaddr;
  wire clint_wvalid, clint_wready;    wire [31:0] clint_wdata;   wire [3:0] clint_wstrb;
  wire clint_bvalid, clint_bready;    wire [1:0] clint_bresp;

  wire mem_arvalid, mem_arready;  wire [31:0] mem_araddr;
  wire mem_rvalid, mem_rready;    wire [31:0] mem_rdata;   wire [1:0] mem_rresp;
  wire mem_awvalid, mem_awready;  wire [31:0] mem_awaddr;
  wire mem_wvalid, mem_wready;    wire [31:0] mem_wdata_axi;   wire [3:0] mem_wstrb;
  wire mem_bvalid, mem_bready;    wire [1:0] mem_bresp;

  AXI_Interconnect axi_ic (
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

      .o_uart_arvalid(uart_arvalid), .i_uart_arready(uart_arready), .o_uart_araddr(uart_araddr),
      .i_uart_rvalid(uart_rvalid),   .o_uart_rready(uart_rready),   .i_uart_rdata(uart_rdata), .i_uart_rresp(uart_rresp),
      .o_uart_awvalid(uart_awvalid), .i_uart_awready(uart_awready), .o_uart_awaddr(uart_awaddr),
      .o_uart_wvalid(uart_wvalid),   .i_uart_wready(uart_wready),   .o_uart_wdata(uart_wdata), .o_uart_wstrb(uart_wstrb),
      .i_uart_bvalid(uart_bvalid),   .o_uart_bready(uart_bready),   .i_uart_bresp(uart_bresp),

      .o_clint_arvalid(clint_arvalid), .i_clint_arready(clint_arready), .o_clint_araddr(clint_araddr),
      .i_clint_rvalid(clint_rvalid),   .o_clint_rready(clint_rready),   .i_clint_rdata(clint_rdata), .i_clint_rresp(clint_rresp),
      .o_clint_awvalid(clint_awvalid), .i_clint_awready(clint_awready), .o_clint_awaddr(clint_awaddr),
      .o_clint_wvalid(clint_wvalid),   .i_clint_wready(clint_wready),   .o_clint_wdata(clint_wdata), .o_clint_wstrb(clint_wstrb),
      .i_clint_bvalid(clint_bvalid),   .o_clint_bready(clint_bready),   .i_clint_bresp(clint_bresp),

      .o_mem_arvalid(mem_arvalid), .i_mem_arready(mem_arready), .o_mem_araddr(mem_araddr),
      .i_mem_rvalid(mem_rvalid),   .o_mem_rready(mem_rready),   .i_mem_rdata(mem_rdata), .i_mem_rresp(mem_rresp),
      .o_mem_awvalid(mem_awvalid), .i_mem_awready(mem_awready), .o_mem_awaddr(mem_awaddr),
      .o_mem_wvalid(mem_wvalid),   .i_mem_wready(mem_wready),   .o_mem_wdata(mem_wdata_axi), .o_mem_wstrb(mem_wstrb),
      .i_mem_bvalid(mem_bvalid),   .o_mem_bready(mem_bready),   .i_mem_bresp(mem_bresp)
  );

  AXI_UART uart (
      .clk(clk), .rst(rst),
      .i_arvalid(uart_arvalid), .o_arready(uart_arready), .i_araddr(uart_araddr),
      .o_rvalid(uart_rvalid),   .i_rready(uart_rready),   .o_rdata(uart_rdata), .o_rresp(uart_rresp),
      .i_awvalid(uart_awvalid), .o_awready(uart_awready), .i_awaddr(uart_awaddr),
      .i_wvalid(uart_wvalid),   .o_wready(uart_wready),   .i_wdata(uart_wdata), .i_wstrb(uart_wstrb),
      .o_bvalid(uart_bvalid),   .i_bready(uart_bready),   .o_bresp(uart_bresp)
  );

  AXI_CLINT clint (
      .clk(clk), .rst(rst),
      .i_arvalid(clint_arvalid), .o_arready(clint_arready), .i_araddr(clint_araddr),
      .o_rvalid(clint_rvalid),   .i_rready(clint_rready),   .o_rdata(clint_rdata), .o_rresp(clint_rresp),
      .i_awvalid(clint_awvalid), .o_awready(clint_awready), .i_awaddr(clint_awaddr),
      .i_wvalid(clint_wvalid),   .o_wready(clint_wready),   .i_wdata(clint_wdata), .i_wstrb(clint_wstrb),
      .o_bvalid(clint_bvalid),   .i_bready(clint_bready),   .o_bresp(clint_bresp)
  );

  Memory #(.ADDR_WIDTH(8), .DATA_WIDTH(32)) mem (
      .clk(clk), .rst(rst),
      .i_arvalid(mem_arvalid), .o_arready(mem_arready), .i_araddr(mem_araddr),
      .o_rvalid(mem_rvalid),   .i_rready(mem_rready),   .o_rdata(mem_rdata), .o_rresp(mem_rresp),
      .i_awvalid(mem_awvalid), .o_awready(mem_awready), .i_awaddr(mem_awaddr),
      .i_wvalid(mem_wvalid),   .o_wready(mem_wready),   .i_wdata(mem_wdata_axi), .i_wstrb(mem_wstrb),
      .o_bvalid(mem_bvalid),   .i_bready(mem_bready),   .o_bresp(mem_bresp)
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
