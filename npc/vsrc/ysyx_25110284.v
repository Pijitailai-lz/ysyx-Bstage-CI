`include "NPC_defines.v"

module ysyx_25110284 #(
  parameter integer ICACHE_INDEX_BITS = 4,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input  clock,
  input  reset,
  input  io_interrupt,

  // AXI4 master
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

  // AXI4 slave: unused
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
  ,
  // 提交级观察接口
  output [31:0] pc,
  output [31:0] inst,
  output [31:0] next_pc,
  output [31:0] fetch_pc,
  output [63:0] commit_fetch_cycle,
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
  wire [31:0] pc, inst, next_pc, fetch_pc;
  wire [63:0] commit_fetch_cycle;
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
  wire [31:0] pc, inst, next_pc, fetch_pc;
  wire        inst_valid;
`endif

  // ---------------------------------------------------------------- IF ---
  wire id_valid;
  wire id_ready;
  if_to_id_bundle_t id_bits;

  // ---------------------------------------------------------------- ID ---
  inst_decode_bundle_t idu_bundle;
  wire [31:0] id_rs1_data;
  wire [31:0] id_rs2_data;
  wire        id_stall;

  wire                ex_valid;
  wire                ex_ready;
  id_to_ex_bundle_t   ex_bits;

  // ---------------------------------------------------------------- EX ---
  wire redirect_valid;
  wire [31:0] redirect_target;
  wire icache_flush;

  wire                ex_mem_valid;
  wire                mem_ready;
  ex_to_mem_bundle_t  ex_mem_bits;

  // --------------------------------------------------------------- MEM ---
  wire                wb_valid;
  mem_to_wb_bundle_t  wb_bits;

  // ---------------------------------------------------------------- WB ---
  wire [31:0] wb_write_data;
  wire        wb_write_en;
  wire [31:0] wb_CSR_wdata;
  wire        wb_CSR_en;

  // --------------------------------------------------------------- CSR ---
  wire [31:0] CSR_rdata;
  wire [31:0] mtvec_data;
  wire [31:0] mepc_data;

  wire [31:0] alu_result;

`ifndef YOSYS
  wire [31:0] ebreak_code;
  wire        ifu_fetch_event;
  wire        ifu_fetch_stalled;
  wire        lsu_mem_ren, lsu_mem_wen;
  wire [31:0] lsu_mem_wdata;
  wire  [3:0] lsu_mem_wmask;
`endif

  axi_m2s_bundle_t ifu_m2s;
  axi_s2m_bundle_t ifu_s2m;
  axi_m2s_bundle_t lsu_m2s;
  axi_s2m_bundle_t lsu_s2m;
  axi_m2s_bundle_t soc_m2s;
  axi_s2m_bundle_t soc_s2m;

  // ========================================================= Output probes =
  assign inst_valid = wb_valid;
  assign pc         = wb_bits.pc;
  assign inst       = wb_bits.inst;
  assign next_pc    = wb_bits.next_pc;
  assign alu_result = wb_bits.alu_result;

`ifndef YOSYS
  assign commit_fetch_cycle = wb_bits.fetch_cycle;
  assign illegal_inst = wb_bits.idu_bundle.illegal_inst;
  assign mem_ren      = wb_bits.idu_bundle.is_load;
  assign mem_wen      = wb_bits.idu_bundle.is_store;
  assign mem_wdata    = lsu_mem_wdata;
  assign mem_wmask    = lsu_mem_wmask;
`endif

`ifndef YOSYS
`ifdef NPC_TARGET
  assign lsu_axi_awaddr = lsu_m2s.awaddr;
  assign lsu_axi_araddr = lsu_m2s.araddr;

  assign ifu_r_fire  = ifu_fetch_event;
  assign ifu_ar_fire = ifu_m2s.arvalid & ifu_s2m.arready;
  assign ifu_ar_wait = ifu_m2s.arvalid & ~ifu_s2m.arready;
  assign ifu_r_wait  = ifu_m2s.rready & ~ifu_s2m.rvalid;
  assign lsu_r_fire  = lsu_m2s.rready & lsu_s2m.rvalid;
  assign lsu_b_fire  = lsu_m2s.bready & lsu_s2m.bvalid;
`endif
`endif

`ifndef YOSYS
`ifdef SOC_TARGET
  assign ifu_r_fire  = ifu_fetch_event;
  assign ifu_ar_fire = ifu_m2s.arvalid & ifu_s2m.arready;
  assign ifu_ar_wait = ifu_m2s.arvalid & ~ifu_s2m.arready;
  assign ifu_r_wait  = ifu_m2s.rready & ~ifu_s2m.rvalid;
  assign lsu_r_fire  = lsu_m2s.rready & lsu_s2m.rvalid;
  assign lsu_b_fire  = lsu_m2s.bready & lsu_s2m.bvalid;
`endif
`endif

  // ============================================================ AXI4 bus ==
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

  // ================================================================ IF ===
  ysyx_25110284_IFU #(
    .ICACHE_INDEX_BITS(ICACHE_INDEX_BITS),
    .ICACHE_BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) ifu_inst (
    .clk(clock),
    .rst(reset),
    .redirect_valid(redirect_valid),
    .redirect_target(redirect_target),
    .icache_flush(icache_flush),
    .id_ready(id_ready),
    .id_valid(id_valid),
    .id_bits(id_bits),
    .fetch_pc(fetch_pc),
    .axi_m2s(ifu_m2s),
    .axi_s2m(ifu_s2m)
`ifndef YOSYS
    ,
    .fetch_event(ifu_fetch_event),
    .fetch_stalled(ifu_fetch_stalled),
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

  // ================================================================ ID ===
  ysyx_25110284_RegisterFile #(
    .ADDR_WIDTH(4),
    .DATA_WIDTH(32)
  ) regfile_inst (
    .clk(clock),
    .wen(wb_valid && wb_write_en),
    .waddr(wb_bits.rd[3:0]),
    .wdata(wb_write_data),
    .raddr1(id_bits.inst[18:15]),
    .raddr2(id_bits.inst[23:20]),
    .rdata1(id_rs1_data),
    .rdata2(id_rs2_data)
`ifndef YOSYS
    , .rdata10(ebreak_code)
`endif
  );

  // 当前不做数据前递，依赖在途写寄存器时冻结 ID。
  wire [3:0] id_rs1_idx = id_bits.inst[18:15];
  wire [3:0] id_rs2_idx = id_bits.inst[23:20];
  wire id_uses_rs1 = ysyx_inst_uses_rs1(idu_bundle);
  wire id_uses_rs2 = ysyx_inst_uses_rs2(idu_bundle);

  wire ex_writes_rd =
      ex_valid && ysyx_inst_writes_rd(ex_bits.idu_bundle) &&
      (ex_bits.rd[3:0] != 4'd0);
  wire mem_writes_rd =
      ex_mem_valid && ysyx_inst_writes_rd(ex_mem_bits.idu_bundle) &&
      (ex_mem_bits.rd[3:0] != 4'd0);
  wire wb_writes_rd =
      wb_valid && ysyx_inst_writes_rd(wb_bits.idu_bundle) &&
      (wb_bits.rd[3:0] != 4'd0);

  wire data_hazard =
      id_valid &&
      ((id_uses_rs1 && (id_rs1_idx != 4'd0) &&
        ((ex_writes_rd  && (ex_bits.rd[3:0]     == id_rs1_idx)) ||
         (mem_writes_rd && (ex_mem_bits.rd[3:0] == id_rs1_idx)) ||
         (wb_writes_rd  && (wb_bits.rd[3:0]     == id_rs1_idx)))) ||
       (id_uses_rs2 && (id_rs2_idx != 4'd0) &&
        ((ex_writes_rd  && (ex_bits.rd[3:0]     == id_rs2_idx)) ||
         (mem_writes_rd && (ex_mem_bits.rd[3:0] == id_rs2_idx)) ||
         (wb_writes_rd  && (wb_bits.rd[3:0]     == id_rs2_idx)))));

  wire csr_hazard =
      id_valid && ysyx_inst_is_csr(idu_bundle) &&
      ((ex_valid     && ysyx_inst_is_csr(ex_bits.idu_bundle)) ||
       (ex_mem_valid && ysyx_inst_is_csr(ex_mem_bits.idu_bundle)) ||
       (wb_valid     && ysyx_inst_is_csr(wb_bits.idu_bundle)));

  assign id_stall = data_hazard || csr_hazard;

  ysyx_25110284_IDU idu_inst (
    .clk(clock),
    .rst(reset),
    .id_valid(id_valid),
    .id_ready(id_ready),
    .id_bits(id_bits),
    .rs1_data(id_rs1_data),
    .rs2_data(id_rs2_data),
    .id_stall(id_stall),
    .flush(redirect_valid),
    .ex_ready(ex_ready),
    .ex_valid(ex_valid),
    .ex_bits(ex_bits),
    .idu_bundle(idu_bundle)
  );

  // ================================================================ EX ===
  ysyx_25110284_EXU exu_inst (
    .clk(clock),
    .rst(reset),
    .ex_valid(ex_valid),
    .ex_ready(ex_ready),
    .ex_bits(ex_bits),
    .mem_ready(mem_ready),
    .mem_valid(ex_mem_valid),
    .mem_bits(ex_mem_bits),
    .CSR_rdata(CSR_rdata),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .redirect_valid(redirect_valid),
    .redirect_target(redirect_target),
    .icache_flush(icache_flush)
  );

  // =============================================================== MEM ===
  ysyx_25110284_LSU lsu_inst (
    .clk(clock),
    .rst(reset),
    .mem_valid(ex_mem_valid),
    .mem_ready(mem_ready),
    .mem_bits(ex_mem_bits),
    .wb_ready(1'b1),
    .wb_valid(wb_valid),
    .wb_bits(wb_bits)
`ifndef YOSYS
    ,
    .pc(ex_mem_bits.pc),
    .mem_ren(lsu_mem_ren),
    .mem_wen(lsu_mem_wen),
    .mem_wdata(lsu_mem_wdata),
    .mem_wmask(lsu_mem_wmask)
`endif
    ,
    .axi_m2s(lsu_m2s),
    .axi_s2m(lsu_s2m)
  );

  // ================================================================ WB ===
  ysyx_25110284_WBU wbu_inst (
    .clk(clock),
    .rst(reset),
    .wb_valid(wb_valid),
    .wb_bits(wb_bits)
`ifndef YOSYS
    , .ebreak_code(ebreak_code)
`endif
    ,
    .write_data(wb_write_data),
    .CSR_wdata(wb_CSR_wdata),
    .write_en(wb_write_en),
    .CSR_en(wb_CSR_en)
  );

  // =============================================================== CSR ===
  ysyx_25110284_CSR csr_inst (
    .clk(clock),
    .rst(reset),
    .ex_valid(ex_valid),
    .ex_addr(ex_bits.inst[31:20]),
    .rdata(CSR_rdata),
    .wb_valid(wb_valid),
    .wb_pc(wb_bits.pc),
    .wb_addr(wb_bits.inst[31:20]),
    .wb_en(wb_CSR_en),
    .wb_wdata(wb_CSR_wdata),
    .wb_bundle(wb_bits.idu_bundle),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data)
  );

endmodule
