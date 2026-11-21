`include "NPC_defines.v"

module ysyx_25110284 #(
  parameter integer ICACHE_INDEX_BITS = 4,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input  clock,
  input  reset,
  input  io_interrupt,

  // AXI4 master: NPC -> ysyxSoC
  input         io_master_awready,
  output        io_master_awvalid,
  output [31:0] io_master_awaddr,
  output  [3:0] io_master_awid,
  output  [7:0] io_master_awlen,
  output  [2:0] io_master_awsize,
  output  [1:0] io_master_awburst,
  input         io_master_wready,
  output        io_master_wvalid,
  output [31:0] io_master_wdata,
  output  [3:0] io_master_wstrb,
  output        io_master_wlast,
  output        io_master_bready,
  input         io_master_bvalid,
  input   [1:0] io_master_bresp,
  input   [3:0] io_master_bid,
  input         io_master_arready,
  output        io_master_arvalid,
  output [31:0] io_master_araddr,
  output  [3:0] io_master_arid,
  output  [7:0] io_master_arlen,
  output  [2:0] io_master_arsize,
  output  [1:0] io_master_arburst,
  output        io_master_rready,
  input         io_master_rvalid,
  input   [1:0] io_master_rresp,
  input  [31:0] io_master_rdata,
  input         io_master_rlast,
  input   [3:0] io_master_rid,

  // AXI4 slave: currently unused by this CPU; outputs are tied to zero.
  output        io_slave_awready,
  input         io_slave_awvalid,
  input  [31:0] io_slave_awaddr,
  input   [3:0] io_slave_awid,
  input   [7:0] io_slave_awlen,
  input   [2:0] io_slave_awsize,
  input   [1:0] io_slave_awburst,
  output        io_slave_wready,
  input         io_slave_wvalid,
  input  [31:0] io_slave_wdata,
  input   [3:0] io_slave_wstrb,
  input         io_slave_wlast,
  input         io_slave_bready,
  output        io_slave_bvalid,
  output  [1:0] io_slave_bresp,
  output  [3:0] io_slave_bid,
  output        io_slave_arready,
  input         io_slave_arvalid,
  input  [31:0] io_slave_araddr,
  input   [3:0] io_slave_arid,
  input   [7:0] io_slave_arlen,
  input   [2:0] io_slave_arsize,
  input   [1:0] io_slave_arburst,
  input         io_slave_rready,
  output        io_slave_rvalid,
  output  [1:0] io_slave_rresp,
  output [31:0] io_slave_rdata,
  output        io_slave_rlast,
  output  [3:0] io_slave_rid

`ifndef YOSYS
`ifdef NPC_TARGET
  // Standalone NPC monitor ports; omitted from the SoC CPU interface.
  ,
  output [31:0] pc,
  output [31:0] inst,
  output [31:0] next_pc,
  output        mem_ren,
  output        mem_wen,
  output [31:0] mem_wdata,
  output  [3:0] mem_wmask,
  output [31:0] lsu_axi_awaddr,
  output [31:0] lsu_axi_araddr,
  output        inst_valid,
  output        ifu_r_fire,
  output        ifu_ar_fire,
  output        ifu_ar_wait,
  output        ifu_r_wait,
  output        ifu_icache_hit,
  output        ifu_icache_miss,
  output        ifu_icache_bypass,
  output        ifu_icache_lookup,
  output        ifu_icache_hit_resp,
  output        ifu_icache_fill_resp,
  output        ifu_icache_bypass_resp,
  output        ifu_icache_miss_wait,
  output        lsu_r_fire,
  output        lsu_b_fire,
  output        illegal_inst
`endif
`endif
);

`ifndef YOSYS
`ifdef SOC_TARGET
  // Internal pipeline observation signals when embedded in ysyxSoC.
  wire [31:0] pc, inst, next_pc;
  wire        mem_ren, mem_wen;
  wire [31:0] mem_wdata;
  wire  [3:0] mem_wmask;
  wire        inst_valid, illegal_inst;
  wire        ifu_r_fire, ifu_ar_fire, ifu_ar_wait, ifu_r_wait;
  wire        ifu_icache_hit, ifu_icache_miss, ifu_icache_bypass;
  wire        ifu_icache_lookup, ifu_icache_hit_resp;
  wire        ifu_icache_fill_resp, ifu_icache_bypass_resp;
  wire        ifu_icache_miss_wait;
  wire        lsu_r_fire, lsu_b_fire;
`endif
`endif

`ifdef YOSYS
  wire [31:0] pc, inst, next_pc;
  wire        inst_valid;
`endif

  wire [4:0]  rd , rs1, rs2;
  wire [31:0] rs1_data, rs2_data;
  wire [11:0] CSR_addr;
  wire [31:0] CSR_alu_result ;
  wire [31:0] CSR_rdata, CSR_wdata, mtvec_data, mepc_data;
  wire        CSR_en;
  wire [31:0] alu_result, load_data, write_data;
  wire        write_en;
  wire        lsu_stall;
`ifndef YOSYS
  wire [31:0] ebreak_code;
`endif
  inst_decode_bundle_t idu_bundle;
  wire        icache_flush = inst_valid && idu_bundle.is_fence_i;

  assign rs1 = inst[19:15];
  assign rs2 = inst[24:20];
  assign rd = inst[11:7];
  assign CSR_addr = inst[31:20];

  // IFU/LSU 各使用一组主机输出捆和一组从机返回捆。
  axi_m2s_bundle_t ifu_m2s;
  axi_s2m_bundle_t ifu_s2m;
`ifndef YOSYS
  wire ifu_fetch_event;
`endif

  axi_m2s_bundle_t lsu_m2s;
  axi_s2m_bundle_t lsu_s2m;

  axi_m2s_bundle_t soc_m2s;
  axi_s2m_bundle_t soc_s2m;

`ifndef YOSYS
`ifdef NPC_TARGET
  // mtrace uses the real AXI byte addresses instead of the old aligned mem_addr.
  assign lsu_axi_awaddr  = lsu_m2s.awaddr;
  assign lsu_axi_araddr  = lsu_m2s.araddr;

  // Simulation-only statistics events exported to the C++ testbench.
  assign ifu_r_fire = ifu_fetch_event;
  assign ifu_ar_fire = ifu_m2s.arvalid & ifu_s2m.arready;
  assign ifu_ar_wait = ifu_m2s.arvalid & ~ifu_s2m.arready;
  assign ifu_r_wait = ifu_m2s.rready & ~ifu_s2m.rvalid;
  assign lsu_r_fire = lsu_m2s.rready & lsu_s2m.rvalid;
  assign lsu_b_fire = lsu_m2s.bready & lsu_s2m.bvalid;
`endif
`endif

`ifndef YOSYS
`ifdef SOC_TARGET
  // Simulation-only events consumed by the SoC performance counters.
  assign ifu_r_fire  = ifu_fetch_event;
  assign ifu_ar_fire = ifu_m2s.arvalid & ifu_s2m.arready;
  assign ifu_ar_wait = ifu_m2s.arvalid & ~ifu_s2m.arready;
  assign ifu_r_wait  = ifu_m2s.rready & ~ifu_s2m.rvalid;
  assign lsu_r_fire  = lsu_m2s.rready & lsu_s2m.rvalid;
  assign lsu_b_fire  = lsu_m2s.bready & lsu_s2m.bvalid;
`endif
`endif

  // Flatten the SoC-facing AXI bundle at the CPU top-level.
  assign io_master_awvalid = soc_m2s.awvalid;
  assign io_master_awaddr  = soc_m2s.awaddr;
  assign io_master_awid    = soc_m2s.awid;
  assign io_master_awlen   = soc_m2s.awlen;
  assign io_master_awsize  = soc_m2s.awsize;
  assign io_master_awburst = soc_m2s.awburst;
  assign io_master_wvalid  = soc_m2s.wvalid;
  assign io_master_wdata   = soc_m2s.wdata;
  assign io_master_wstrb   = soc_m2s.wstrb;
  assign io_master_wlast   = soc_m2s.wlast;
  assign io_master_bready  = soc_m2s.bready;
  assign io_master_arvalid = soc_m2s.arvalid;
  assign io_master_araddr  = soc_m2s.araddr;
  assign io_master_arid    = soc_m2s.arid;
  assign io_master_arlen   = soc_m2s.arlen;
  assign io_master_arsize  = soc_m2s.arsize;
  assign io_master_arburst = soc_m2s.arburst;
  assign io_master_rready  = soc_m2s.rready;

  always @(*) begin
    soc_s2m = '0;
    soc_s2m.awready = io_master_awready;
    soc_s2m.wready  = io_master_wready;
    soc_s2m.bvalid  = io_master_bvalid;
    soc_s2m.bresp   = io_master_bresp;
    soc_s2m.bid     = io_master_bid;
    soc_s2m.arready = io_master_arready;
    soc_s2m.rvalid  = io_master_rvalid;
    soc_s2m.rresp   = io_master_rresp;
    soc_s2m.rdata   = io_master_rdata;
    soc_s2m.rlast   = io_master_rlast;
    soc_s2m.rid     = io_master_rid;
  end

  // The CPU does not expose a slave service in this stage.
  assign io_slave_awready = 1'b0;
  assign io_slave_wready  = 1'b0;
  assign io_slave_bvalid  = 1'b0;
  assign io_slave_bresp   = 2'b0;
  assign io_slave_bid     = 4'b0;
  assign io_slave_arready = 1'b0;
  assign io_slave_rvalid  = 1'b0;
  assign io_slave_rresp   = 2'b0;
  assign io_slave_rdata   = 32'b0;
  assign io_slave_rlast   = 1'b0;
  assign io_slave_rid     = 4'b0;

  ysyx_25110284_AXI_Interconnect axi_ic (
      .clk(clock),
      .rst(reset),

      .ifu_m2s(ifu_m2s),
      .ifu_s2m(ifu_s2m),
      .lsu_m2s(lsu_m2s),
      .lsu_s2m(lsu_s2m),
      .soc_m2s(soc_m2s),
      .soc_s2m(soc_s2m)
  );

  ysyx_25110284_RegisterFile #(.ADDR_WIDTH(4), .DATA_WIDTH(32)) regfile_inst (
      .clk(clock),
      .wen(write_en & inst_valid & ~lsu_stall),
      .waddr(rd[3:0]),
      .wdata(write_data),
      .raddr1(rs1[3:0]),
      .raddr2(rs2[3:0]),
      .rdata1(rs1_data),
      .rdata2(rs2_data)
`ifndef YOSYS
      , .rdata10(ebreak_code)
`endif
  );

  ysyx_25110284_CSR csr_inst (
    .clk(clock), .rst(reset), .pc(pc),
    .valid(inst_valid),
    .idu_bundle(idu_bundle),
    .mtvec_data(mtvec_data), .mepc_data(mepc_data),
    .en(CSR_en & inst_valid),
    .addr(CSR_addr), .wdata(CSR_wdata), .rdata(CSR_rdata)
  );

  ysyx_25110284_IFU #(
    .ICACHE_INDEX_BITS(ICACHE_INDEX_BITS),
    .ICACHE_BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) ifu_inst (
    .clk(clock),
    .rst(reset),
    .lsu_stall(lsu_stall),
    .next_pc(next_pc),
    .icache_flush(icache_flush),

    .axi_m2s(ifu_m2s),
    .axi_s2m(ifu_s2m),

    // 取指结果
    .inst(inst),
    .pc(pc),
    .inst_valid(inst_valid)
`ifndef YOSYS
    , 
    .fetch_event(ifu_fetch_event),
    .icache_hit(ifu_icache_hit),
    .icache_miss(ifu_icache_miss),
    .icache_bypass(ifu_icache_bypass),
    .icache_lookup(ifu_icache_lookup),
    .icache_hit_resp(ifu_icache_hit_resp),
    .icache_fill_resp(ifu_icache_fill_resp),
    .icache_bypass_resp(ifu_icache_bypass_resp),
    .icache_miss_wait(ifu_icache_miss_wait)
`endif
  );

  ysyx_25110284_IDU idu_inst (.inst(inst), .idu_bundle(idu_bundle));

  ysyx_25110284_EXU exu_inst (
    .pc(pc), .idu_bundle(idu_bundle),
    .rs1_data(rs1_data), .rs2_data(rs2_data), .CSR_rdata(CSR_rdata),
    .CSR_alu_result(CSR_alu_result), .alu_result(alu_result)
  );

  ysyx_25110284_LSU lsu_inst (
    .clk(clock),
    .rst(reset)
`ifndef YOSYS
    , 
    .pc(pc)
`endif
    , .idu_bundle(idu_bundle),
    .inst_valid(inst_valid),
    .alu_result(alu_result),
    .rs2_data(rs2_data),

    .axi_m2s(lsu_m2s),
    .axi_s2m(lsu_s2m),

    .load_data(load_data)
`ifndef YOSYS
    , 
    .mem_ren(mem_ren),
    .mem_wen(mem_wen),
    .mem_wdata(mem_wdata),
    .mem_wmask(mem_wmask)
`endif
    , 
    .lsu_stall(lsu_stall)
  );

  ysyx_25110284_WBU wbu_inst (
    .clk(clock), .rst(reset), .rd(rd),
    .idu_bundle(idu_bundle), .alu_result(alu_result),
    .load_data(load_data), .current_pc(pc),
`ifndef YOSYS
    .ebreak_code(ebreak_code),
`endif
    .CSR_alu_result(CSR_alu_result),
    .CSR_en(CSR_en), .CSR_wdata(CSR_wdata),
    .mtvec_data(mtvec_data), .mepc_data(mepc_data),
    .next_pc(next_pc), .write_data(write_data), .write_en(write_en)
  );

`ifndef YOSYS
  assign illegal_inst = idu_bundle.illegal_inst;
`endif

endmodule
