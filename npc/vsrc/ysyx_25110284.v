`include "NPC_defines.v"

module ysyx_25110284 #(
  parameter integer ICACHE_INDEX_BITS = 2,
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

`ifdef NPC_TARGET
  // 仿真停机指示；进入异常处理后保持为低。
  , output        sim_halt,
  output [31:0]   sim_halt_code
`endif
);

  //总线信号
  axi_m2s_bundle_t ifu_m2s;
  axi_s2m_bundle_t ifu_s2m;
  axi_m2s_bundle_t lsu_m2s;
  axi_s2m_bundle_t lsu_s2m;
  axi_m2s_bundle_t soc_m2s;
  axi_s2m_bundle_t soc_s2m;

  // ---------------------------------------------------------------- IF ---
  wire if_to_id_valid;
  wire id_to_if_stall;
  if_to_id_bundle_t if_to_id_bits;
  wire [31:0] bpu_pc;
  wire        bpu_hit;
  wire        bpu_taken;
  wire [31:0] bpu_target;

  // ---------------------------------------------------------------- ID ---
  inst_decode_bundle_t idu_bundle;
  wire [31:0] id_rs1_data;
  wire [31:0] id_rs2_data;
  wire        id_hazard;

  wire                id_to_ex_valid;
  wire                ex_to_id_stall;
  id_to_ex_bundle_t   id_to_ex_bits;

  // ---------------------------------------------------------------- EX ---
  wire fence_icache_flush;
  wire ex_redirect_valid;
  wire [31:0] ex_redirect_target;
  wire [31:0] ex_forward_data;
  wire        ex_bpu_update_valid;
  wire [31:0] ex_bpu_update_pc;
  wire [31:0] ex_bpu_update_target;
  wire        ex_bpu_update_taken;

  wire                ex_to_ls_valid;
  wire                ls_to_ex_stall;
  ex_to_ls_bundle_t  ex_to_ls_bits;

  // ---------------------------------------------------------------- LS ---
  wire                ls_to_wb_valid;
  ls_to_wb_bundle_t  ls_to_wb_bits;
  wire [31:0]         ls_forward_data;
  wire                ls_forward_ready;

  // ---------------------------------------------------------------- WB ---
  wire [31:0] wb_write_data;
  wire        wb_write_en;
  wire [31:0] wb_CSR_wdata;
  wire        csr_write_en;
  wire        exception_valid;
  wire [3:0]  exception_cause;
  wire [31:0] exception_pc;

  // --------------------------------------------------------------- CSR ---
  wire [31:0] CSR_rdata;
  wire [31:0] mtvec_data;
  wire [31:0] mepc_data;

  wire [31:0] ebreak_code;

`ifndef YOSYS
  // 子模块输出观察信号：Icarus 要求实例化前声明。
  wire [31:0] PCTrace_fetch_pc;
  wire  [3:0] PCTrace_ifu_status;
  wire  [1:0] MTrace_lsu_complete;
  wire [31:0] MTrace_wdata;
  wire  [3:0] MTrace_wmask;
`ifdef RTL_STATISTICS
  wire  [1:0] STA_ifu_cache_result;
  wire        STA_ifu_miss_wait;
  wire  [1:0] STA_lsu_access_type;
  wire  [1:0] STA_lsu_complete;
  wire        STA_lsu_stalled;
`endif
`endif

  // ------------------------------------------------------- 全局控制 ---
  wire        redirect_valid;
  wire [31:0] redirect_target;

  //WB提交异常时，异常重定向优先于EX阶段产生的分支/跳转重定向。
  assign redirect_valid =
      exception_valid || ex_redirect_valid;
  assign redirect_target =
      exception_valid ? mtvec_data : ex_redirect_target;

  // ================================================================ IF ===
  ysyx_25110284_IFU #(
    .ICACHE_INDEX_BITS(ICACHE_INDEX_BITS),
    .ICACHE_BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) ifu_inst (
    .clk(clock),
    .rst(reset),
    .redirect_valid(redirect_valid),
    .redirect_target(redirect_target),
    .fence_icache_flush(fence_icache_flush),
    .id_to_if_stall(id_to_if_stall),
    .if_to_id_valid(if_to_id_valid),
    .if_to_id_bits(if_to_id_bits),
    .bpu_pc(bpu_pc),
    .bpu_hit(bpu_hit),
    .bpu_taken(bpu_taken),
    .bpu_target(bpu_target),
    .axi_m2s(ifu_m2s),
    .axi_s2m(ifu_s2m)
`ifndef YOSYS
    ,
    .PCTrace_fetch_pc(PCTrace_fetch_pc),
    .PCTrace_status(PCTrace_ifu_status)
`ifdef RTL_STATISTICS
    ,
    .STA_ifu_cache_result(STA_ifu_cache_result),
    .STA_ifu_miss_wait(STA_ifu_miss_wait)
`endif
`endif
  );

  // ================================================================ BPU ===
  ysyx_25110284_BPU bpu_inst (
    .clk(clock),
    .rst(reset),
    .flush(fence_icache_flush),
    .lookup_pc(bpu_pc),
    .lookup_hit(bpu_hit),
    .lookup_predict_taken(bpu_taken),
    .lookup_target(bpu_target),
    .update_valid(ex_bpu_update_valid),
    .update_pc(ex_bpu_update_pc),
    .update_target(ex_bpu_update_target),
    .update_predict_taken(ex_bpu_update_taken)
  );

  // ------------------------------------------------------- RegisterFile ---
  wire [31:0] rf_rs1_data;
  wire [31:0] rf_rs2_data;

  // ================================================================ ID ===
  ysyx_25110284_RegisterFile #(
    .ADDR_WIDTH(4),
    .DATA_WIDTH(32)
  ) regfile_inst (
    .clk(clock),
    .wen(wb_write_en),
    .waddr(ls_to_wb_bits.rd[3:0]),
    .wdata(wb_write_data),
    .raddr1(if_to_id_bits.inst[18:15]),
    .raddr2(if_to_id_bits.inst[23:20]),
    .rdata1(rf_rs1_data),
    .rdata2(rf_rs2_data),
    .rdata10(ebreak_code)
  );

  ysyx_25110284_HazardUnit hazard_unit (
    .if_to_id_valid(if_to_id_valid),
    .if_to_id_bits(if_to_id_bits),
    .idu_bundle(idu_bundle),
    .id_to_ex_valid(id_to_ex_valid),
    .id_to_ex_bits(id_to_ex_bits),
    .ex_to_ls_valid(ex_to_ls_valid),
    .ex_to_ls_bits(ex_to_ls_bits),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_bits(ls_to_wb_bits),
    .ls_forward_ready(ls_forward_ready),
    .rf_rs1_data(rf_rs1_data),
    .rf_rs2_data(rf_rs2_data),
    .ex_forward_data(ex_forward_data),
    .ls_forward_data(ls_forward_data),
    .wb_forward_data(wb_write_data),
    .id_hazard(id_hazard),
    .id_rs1_data(id_rs1_data),
    .id_rs2_data(id_rs2_data)
  );

  ysyx_25110284_IDU idu_inst (
    .clk(clock),
    .rst(reset),
    .if_to_id_valid(if_to_id_valid),
    .if_to_id_bits(if_to_id_bits),
    .rs1_data(id_rs1_data),
    .rs2_data(id_rs2_data),
    .id_hazard(id_hazard),
    .ex_to_id_stall(ex_to_id_stall),
    .redirect_valid(redirect_valid),
    .exception_valid(exception_valid),
    .id_to_if_stall(id_to_if_stall),
    .id_to_ex_valid(id_to_ex_valid),
    .id_to_ex_bits(id_to_ex_bits),
    .idu_bundle(idu_bundle)
  );

  // ================================================================ EX ===
  ysyx_25110284_EXU exu_inst (
    .clk(clock),
    .rst(reset),
    .id_to_ex_valid(id_to_ex_valid),
    .ex_to_id_stall(ex_to_id_stall),
    .ex_forward_data(ex_forward_data),
    .id_to_ex_bits(id_to_ex_bits),
    .ls_to_ex_stall(ls_to_ex_stall),
    .exception_valid(exception_valid),
    .ex_to_ls_valid(ex_to_ls_valid),
    .ex_to_ls_bits(ex_to_ls_bits),
    .CSR_rdata(CSR_rdata),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .ex_redirect_valid(ex_redirect_valid),
    .ex_redirect_target(ex_redirect_target),
    .ex_bpu_update_valid(ex_bpu_update_valid),
    .ex_bpu_update_pc(ex_bpu_update_pc),
    .ex_bpu_update_target(ex_bpu_update_target),
    .ex_bpu_update_taken(ex_bpu_update_taken),
    .fence_icache_flush(fence_icache_flush)
  );

  // ================================================================ LS ===
  ysyx_25110284_LSU lsu_inst (
    .clk(clock),
    .rst(reset),
    .ex_to_ls_valid(ex_to_ls_valid),
    .ls_to_ex_stall(ls_to_ex_stall),
    .ls_forward_data(ls_forward_data),
    .ls_forward_ready(ls_forward_ready),
    .exception_valid(exception_valid),
    .ex_to_ls_bits(ex_to_ls_bits),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_bits(ls_to_wb_bits),
    .axi_m2s(lsu_m2s),
    .axi_s2m(lsu_s2m)
`ifndef YOSYS
    ,
    .MTrace_complete(MTrace_lsu_complete),
    .MTrace_wdata(MTrace_wdata),
    .MTrace_wmask(MTrace_wmask)
`ifdef RTL_STATISTICS
    ,
    .STA_lsu_access_type(STA_lsu_access_type),
    .STA_lsu_complete(STA_lsu_complete),
    .STA_lsu_stalled(STA_lsu_stalled)
`endif
`endif
  );

  // ================================================================ WB ===
  ysyx_25110284_WBU wbu_inst (
    .clk(clock),
    .rst(reset),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_bits(ls_to_wb_bits)
`ifndef YOSYS
`ifndef IVERILOG
    ,
    .ebreak_code(ebreak_code),
    .mtvec(mtvec_data)
`endif
`endif
    ,
    .write_data(wb_write_data),
    .CSR_wdata(wb_CSR_wdata),
    .write_en(wb_write_en),
    .csr_write_en(csr_write_en),
    .exception_valid(exception_valid),
    .exception_cause(exception_cause),
    .exception_pc(exception_pc)
  );

  // =============================================================== CSR ===
  ysyx_25110284_CSR csr_inst (
    .clk(clock),
    .rst(reset),
    .id_to_ex_valid(id_to_ex_valid),
    .id_to_ex_addr(id_to_ex_bits.inst[31:20]),
    .rdata(CSR_rdata),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_addr(ls_to_wb_bits.inst[31:20]),
    .csr_write_en(csr_write_en),
    .ls_to_wb_wdata(wb_CSR_wdata),
    .ls_to_wb_bundle(ls_to_wb_bits.idu_bundle),
    .csr_exception_en(exception_valid),
    .exception_cause(exception_cause),
    .exception_pc(exception_pc),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data)
  );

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

  ysyx_25110284_AXI_Interconnect axi_Interconnect (
    .clk(clock),
    .rst(reset),
    .ifu_m2s(ifu_m2s),
    .ifu_s2m(ifu_s2m),
    .lsu_m2s(lsu_m2s),
    .lsu_s2m(lsu_s2m),
    .soc_m2s(soc_m2s),
    .soc_s2m(soc_s2m)
  );

`ifndef YOSYS
  // ======================================================== 仿真调试区 ===
  // 子模块输出观察信号已在实例化前声明，这里放置派生调试信号。
  wire [31:0] pc, inst, next_pc;
  wire [63:0] commit_fetch_cycle;
  wire        ls_ren, ls_wen;
  wire [31:0] alu_result;
  wire        inst_valid, illegal_inst;
  wire [31:0] MTrace_addr;

  assign inst_valid = ls_to_wb_valid;
  assign pc         = ls_to_wb_bits.pc;
  assign inst       = ls_to_wb_bits.inst;
  assign illegal_inst = ls_to_wb_bits.idu_bundle.illegal_inst;
  assign next_pc    = exception_valid
                    ? mtvec_data
                    : ls_to_wb_bits.next_pc;
  assign alu_result = ls_to_wb_bits.alu_result;
  assign commit_fetch_cycle = ls_to_wb_bits.fetch_cycle;
  assign ls_ren      = ls_to_wb_bits.idu_bundle.is_load;
  assign ls_wen      = ls_to_wb_bits.idu_bundle.is_store;
  assign MTrace_addr =
      (MTrace_lsu_complete == 2'd2) ? lsu_m2s.awaddr : lsu_m2s.araddr;

  // ------------------------------------------------------------ AXI 展开 ---
  wire        ifu_master_awvalid;
  wire [31:0] ifu_master_awaddr ;
  wire  [3:0] ifu_master_awid   ;
  wire  [7:0] ifu_master_awlen  ;
  wire  [2:0] ifu_master_awsize ;
  wire  [1:0] ifu_master_awburst;
  wire        ifu_master_wvalid ;
  wire [31:0] ifu_master_wdata  ;
  wire  [3:0] ifu_master_wstrb  ;
  wire        ifu_master_wlast  ;
  wire        ifu_master_bready ;
  wire        ifu_master_arvalid;
  wire [31:0] ifu_master_araddr ;
  wire  [3:0] ifu_master_arid   ;
  wire  [7:0] ifu_master_arlen  ;
  wire  [2:0] ifu_master_arsize ;
  wire  [1:0] ifu_master_arburst;
  wire        ifu_master_rready ;
  wire        ifu_master_awready;
  wire        ifu_master_wready ;
  wire        ifu_master_bvalid ;
  wire  [1:0] ifu_master_bresp  ;
  wire  [3:0] ifu_master_bid    ;
  wire        ifu_master_arready;
  wire        ifu_master_rvalid ;
  wire  [1:0] ifu_master_rresp  ;
  wire [31:0] ifu_master_rdata  ;
  wire        ifu_master_rlast  ;
  wire  [3:0] ifu_master_rid    ;

  wire        lsu_master_awvalid;
  wire [31:0] lsu_master_awaddr ;
  wire  [3:0] lsu_master_awid   ;
  wire  [7:0] lsu_master_awlen  ;
  wire  [2:0] lsu_master_awsize ;
  wire  [1:0] lsu_master_awburst;
  wire        lsu_master_wvalid ;
  wire [31:0] lsu_master_wdata  ;
  wire  [3:0] lsu_master_wstrb  ;
  wire        lsu_master_wlast  ;
  wire        lsu_master_bready ;
  wire        lsu_master_arvalid;
  wire [31:0] lsu_master_araddr ;
  wire  [3:0] lsu_master_arid   ;
  wire  [7:0] lsu_master_arlen  ;
  wire  [2:0] lsu_master_arsize ;
  wire  [1:0] lsu_master_arburst;
  wire        lsu_master_rready ;
  wire        lsu_master_awready;
  wire        lsu_master_wready ;
  wire        lsu_master_bvalid ;
  wire  [1:0] lsu_master_bresp  ;
  wire  [3:0] lsu_master_bid    ;
  wire        lsu_master_arready;
  wire        lsu_master_rvalid ;
  wire  [1:0] lsu_master_rresp  ;
  wire [31:0] lsu_master_rdata  ;
  wire        lsu_master_rlast  ;
  wire  [3:0] lsu_master_rid    ;

  assign ifu_master_awvalid = ifu_m2s.awvalid;
  assign ifu_master_awaddr  = ifu_m2s.awaddr;
  assign ifu_master_awid    = ifu_m2s.awid;
  assign ifu_master_awlen   = ifu_m2s.awlen;
  assign ifu_master_awsize  = ifu_m2s.awsize;
  assign ifu_master_awburst = ifu_m2s.awburst;
  assign ifu_master_wvalid  = ifu_m2s.wvalid;
  assign ifu_master_wdata   = ifu_m2s.wdata;
  assign ifu_master_wstrb   = ifu_m2s.wstrb;
  assign ifu_master_wlast   = ifu_m2s.wlast;
  assign ifu_master_bready  = ifu_m2s.bready;
  assign ifu_master_arvalid = ifu_m2s.arvalid;
  assign ifu_master_araddr  = ifu_m2s.araddr;
  assign ifu_master_arid    = ifu_m2s.arid;
  assign ifu_master_arlen   = ifu_m2s.arlen;
  assign ifu_master_arsize  = ifu_m2s.arsize;
  assign ifu_master_arburst = ifu_m2s.arburst;
  assign ifu_master_rready  = ifu_m2s.rready;
  assign ifu_master_awready = ifu_s2m.awready;
  assign ifu_master_wready  = ifu_s2m.wready;
  assign ifu_master_bvalid  = ifu_s2m.bvalid;
  assign ifu_master_bresp   = ifu_s2m.bresp;
  assign ifu_master_bid     = ifu_s2m.bid;
  assign ifu_master_arready = ifu_s2m.arready;
  assign ifu_master_rvalid  = ifu_s2m.rvalid;
  assign ifu_master_rresp   = ifu_s2m.rresp;
  assign ifu_master_rdata   = ifu_s2m.rdata;
  assign ifu_master_rlast   = ifu_s2m.rlast;
  assign ifu_master_rid     = ifu_s2m.rid;

  assign lsu_master_awvalid = lsu_m2s.awvalid;
  assign lsu_master_awaddr  = lsu_m2s.awaddr;
  assign lsu_master_awid    = lsu_m2s.awid;
  assign lsu_master_awlen   = lsu_m2s.awlen;
  assign lsu_master_awsize  = lsu_m2s.awsize;
  assign lsu_master_awburst = lsu_m2s.awburst;
  assign lsu_master_wvalid  = lsu_m2s.wvalid;
  assign lsu_master_wdata   = lsu_m2s.wdata;
  assign lsu_master_wstrb   = lsu_m2s.wstrb;
  assign lsu_master_wlast   = lsu_m2s.wlast;
  assign lsu_master_bready  = lsu_m2s.bready;
  assign lsu_master_arvalid = lsu_m2s.arvalid;
  assign lsu_master_araddr  = lsu_m2s.araddr;
  assign lsu_master_arid    = lsu_m2s.arid;
  assign lsu_master_arlen   = lsu_m2s.arlen;
  assign lsu_master_arsize  = lsu_m2s.arsize;
  assign lsu_master_arburst = lsu_m2s.arburst;
  assign lsu_master_rready  = lsu_m2s.rready;
  assign lsu_master_awready = lsu_s2m.awready;
  assign lsu_master_wready  = lsu_s2m.wready;
  assign lsu_master_bvalid  = lsu_s2m.bvalid;
  assign lsu_master_bresp   = lsu_s2m.bresp;
  assign lsu_master_bid     = lsu_s2m.bid;
  assign lsu_master_arready = lsu_s2m.arready;
  assign lsu_master_rvalid  = lsu_s2m.rvalid;
  assign lsu_master_rresp   = lsu_s2m.rresp;
  assign lsu_master_rdata   = lsu_s2m.rdata;
  assign lsu_master_rlast   = lsu_s2m.rlast;
  assign lsu_master_rid     = lsu_s2m.rid;

  // ------------------------------------------------------- 流水线握手 ---
  wire if_to_id_free =
      !if_to_id_valid || !id_to_if_stall;
  wire if_can_issue =
      if_to_id_valid && !redirect_valid;
  wire if_to_id_fire =
      if_to_id_free && if_can_issue;

  wire id_to_ex_free =
      !id_to_ex_valid || !ex_to_id_stall;
  wire id_can_issue =
      if_to_id_valid && !id_hazard && !redirect_valid;
  wire id_to_ex_fire =
      id_to_ex_free && id_can_issue;

  wire ex_to_ls_free =
      !ex_to_ls_valid || !ls_to_ex_stall;
  wire ex_can_issue =
      id_to_ex_valid && !exception_valid;
  wire ex_to_ls_fire =
      ex_to_ls_free && ex_can_issue;

  wire ls_to_ex_free = !ls_to_ex_stall;
  wire ls_can_issue =
      ex_to_ls_valid && ls_to_ex_free && !exception_valid;
  wire ls_to_wb_fire =
      ls_can_issue;

  // ------------------------------------------------------ 流水线展开 ---
  wire [31:0] if_to_id_pc = if_to_id_bits.pc;
  wire [31:0] if_to_id_inst = if_to_id_bits.inst;
  wire        if_to_id_exception_valid = if_to_id_bits.exception.valid;
  wire  [3:0] if_to_id_exception_cause = if_to_id_bits.exception.cause;
  wire        if_to_id_bpu_hit = if_to_id_bits.bpu_hit;
  wire        if_to_id_bpu_taken = if_to_id_bits.bpu_taken;
  wire [31:0] if_to_id_bpu_target = if_to_id_bits.bpu_target;
  wire [63:0] if_to_id_fetch_cycle = if_to_id_bits.fetch_cycle;

  // IDU 译码 bundle
  wire [31:0] idu_bundle_imm = idu_bundle.imm;
  wire        idu_bundle_is_add = idu_bundle.is_add;
  wire        idu_bundle_is_sub = idu_bundle.is_sub;
  wire        idu_bundle_is_sll = idu_bundle.is_sll;
  wire        idu_bundle_is_slt = idu_bundle.is_slt;
  wire        idu_bundle_is_sltu = idu_bundle.is_sltu;
  wire        idu_bundle_is_xor = idu_bundle.is_xor;
  wire        idu_bundle_is_srl = idu_bundle.is_srl;
  wire        idu_bundle_is_sra = idu_bundle.is_sra;
  wire        idu_bundle_is_or = idu_bundle.is_or;
  wire        idu_bundle_is_and = idu_bundle.is_and;
  wire        idu_bundle_is_addi = idu_bundle.is_addi;
  wire        idu_bundle_is_slli = idu_bundle.is_slli;
  wire        idu_bundle_is_slti = idu_bundle.is_slti;
  wire        idu_bundle_is_sltiu = idu_bundle.is_sltiu;
  wire        idu_bundle_is_xori = idu_bundle.is_xori;
  wire        idu_bundle_is_srli = idu_bundle.is_srli;
  wire        idu_bundle_is_srai = idu_bundle.is_srai;
  wire        idu_bundle_is_ori = idu_bundle.is_ori;
  wire        idu_bundle_is_andi = idu_bundle.is_andi;
  wire        idu_bundle_is_load = idu_bundle.is_load;
  wire        idu_bundle_is_lb = idu_bundle.is_lb;
  wire        idu_bundle_is_lh = idu_bundle.is_lh;
  wire        idu_bundle_is_lw = idu_bundle.is_lw;
  wire        idu_bundle_is_lbu = idu_bundle.is_lbu;
  wire        idu_bundle_is_lhu = idu_bundle.is_lhu;
  wire        idu_bundle_is_store = idu_bundle.is_store;
  wire        idu_bundle_is_sb = idu_bundle.is_sb;
  wire        idu_bundle_is_sh = idu_bundle.is_sh;
  wire        idu_bundle_is_sw = idu_bundle.is_sw;
  wire        idu_bundle_is_beq = idu_bundle.is_beq;
  wire        idu_bundle_is_bne = idu_bundle.is_bne;
  wire        idu_bundle_is_blt = idu_bundle.is_blt;
  wire        idu_bundle_is_bge = idu_bundle.is_bge;
  wire        idu_bundle_is_bltu = idu_bundle.is_bltu;
  wire        idu_bundle_is_bgeu = idu_bundle.is_bgeu;
  wire        idu_bundle_is_lui = idu_bundle.is_lui;
  wire        idu_bundle_is_auipc = idu_bundle.is_auipc;
  wire        idu_bundle_is_jal = idu_bundle.is_jal;
  wire        idu_bundle_is_jalr = idu_bundle.is_jalr;
  wire        idu_bundle_is_csrrs = idu_bundle.is_csrrs;
  wire        idu_bundle_is_csrrw = idu_bundle.is_csrrw;
  wire        idu_bundle_is_ecall = idu_bundle.is_ecall;
  wire        idu_bundle_is_mret = idu_bundle.is_mret;
  wire        idu_bundle_is_fence_i = idu_bundle.is_fence_i;
  wire        idu_bundle_is_ebreak = idu_bundle.is_ebreak;
  wire        idu_bundle_illegal_inst = idu_bundle.illegal_inst;

  // ID -> EX bundle 顶层字段
  wire [31:0] id_to_ex_pc = id_to_ex_bits.pc;
  wire [31:0] id_to_ex_inst = id_to_ex_bits.inst;
  wire  [4:0] id_to_ex_rd = id_to_ex_bits.rd;
  wire  [4:0] id_to_ex_rs1 = id_to_ex_bits.rs1;
  wire  [4:0] id_to_ex_rs2 = id_to_ex_bits.rs2;
  wire [31:0] id_to_ex_rs1_data = id_to_ex_bits.rs1_data;
  wire [31:0] id_to_ex_rs2_data = id_to_ex_bits.rs2_data;
  wire        id_to_ex_exception_valid = id_to_ex_bits.exception.valid;
  wire  [3:0] id_to_ex_exception_cause = id_to_ex_bits.exception.cause;
  wire        id_to_ex_bpu_hit = id_to_ex_bits.bpu_hit;
  wire        id_to_ex_bpu_taken = id_to_ex_bits.bpu_taken;
  wire [31:0] id_to_ex_bpu_target = id_to_ex_bits.bpu_target;
  wire [63:0] id_to_ex_fetch_cycle = id_to_ex_bits.fetch_cycle;

  // EX -> LS bundle 顶层字段
  wire [31:0] ex_to_ls_pc = ex_to_ls_bits.pc;
  wire [31:0] ex_to_ls_inst = ex_to_ls_bits.inst;
  wire  [4:0] ex_to_ls_rd = ex_to_ls_bits.rd;
  wire [31:0] ex_to_ls_alu_result = ex_to_ls_bits.alu_result;
  wire [31:0] ex_to_ls_store_data = ex_to_ls_bits.store_data;
  wire [31:0] ex_to_ls_CSR_alu_result = ex_to_ls_bits.CSR_alu_result;
  wire [31:0] ex_to_ls_next_pc = ex_to_ls_bits.next_pc;
  wire        ex_to_ls_exception_valid = ex_to_ls_bits.exception.valid;
  wire  [3:0] ex_to_ls_exception_cause = ex_to_ls_bits.exception.cause;
  wire [63:0] ex_to_ls_fetch_cycle = ex_to_ls_bits.fetch_cycle;

  // LS -> WB bundle 顶层字段
  wire [31:0] ls_to_wb_pc = ls_to_wb_bits.pc;
  wire [31:0] ls_to_wb_inst = ls_to_wb_bits.inst;
  wire  [4:0] ls_to_wb_rd = ls_to_wb_bits.rd;
  wire [31:0] ls_to_wb_alu_result = ls_to_wb_bits.alu_result;
  wire [31:0] ls_to_wb_load_data = ls_to_wb_bits.load_data;
  wire [31:0] ls_to_wb_CSR_alu_result = ls_to_wb_bits.CSR_alu_result;
  wire [31:0] ls_to_wb_next_pc = ls_to_wb_bits.next_pc;
  wire        ls_to_wb_exception_valid = ls_to_wb_bits.exception.valid;
  wire  [3:0] ls_to_wb_exception_cause = ls_to_wb_bits.exception.cause;
  wire [63:0] ls_to_wb_fetch_cycle = ls_to_wb_bits.fetch_cycle;

  // ID -> EX 内的译码 bundle
  wire [31:0] id_to_ex_idu_imm = id_to_ex_bits.idu_bundle.imm;
  wire        id_to_ex_idu_is_add = id_to_ex_bits.idu_bundle.is_add;
  wire        id_to_ex_idu_is_sub = id_to_ex_bits.idu_bundle.is_sub;
  wire        id_to_ex_idu_is_sll = id_to_ex_bits.idu_bundle.is_sll;
  wire        id_to_ex_idu_is_slt = id_to_ex_bits.idu_bundle.is_slt;
  wire        id_to_ex_idu_is_sltu = id_to_ex_bits.idu_bundle.is_sltu;
  wire        id_to_ex_idu_is_xor = id_to_ex_bits.idu_bundle.is_xor;
  wire        id_to_ex_idu_is_srl = id_to_ex_bits.idu_bundle.is_srl;
  wire        id_to_ex_idu_is_sra = id_to_ex_bits.idu_bundle.is_sra;
  wire        id_to_ex_idu_is_or = id_to_ex_bits.idu_bundle.is_or;
  wire        id_to_ex_idu_is_and = id_to_ex_bits.idu_bundle.is_and;
  wire        id_to_ex_idu_is_addi = id_to_ex_bits.idu_bundle.is_addi;
  wire        id_to_ex_idu_is_slli = id_to_ex_bits.idu_bundle.is_slli;
  wire        id_to_ex_idu_is_slti = id_to_ex_bits.idu_bundle.is_slti;
  wire        id_to_ex_idu_is_sltiu = id_to_ex_bits.idu_bundle.is_sltiu;
  wire        id_to_ex_idu_is_xori = id_to_ex_bits.idu_bundle.is_xori;
  wire        id_to_ex_idu_is_srli = id_to_ex_bits.idu_bundle.is_srli;
  wire        id_to_ex_idu_is_srai = id_to_ex_bits.idu_bundle.is_srai;
  wire        id_to_ex_idu_is_ori = id_to_ex_bits.idu_bundle.is_ori;
  wire        id_to_ex_idu_is_andi = id_to_ex_bits.idu_bundle.is_andi;
  wire        id_to_ex_idu_is_load = id_to_ex_bits.idu_bundle.is_load;
  wire        id_to_ex_idu_is_lb = id_to_ex_bits.idu_bundle.is_lb;
  wire        id_to_ex_idu_is_lh = id_to_ex_bits.idu_bundle.is_lh;
  wire        id_to_ex_idu_is_lw = id_to_ex_bits.idu_bundle.is_lw;
  wire        id_to_ex_idu_is_lbu = id_to_ex_bits.idu_bundle.is_lbu;
  wire        id_to_ex_idu_is_lhu = id_to_ex_bits.idu_bundle.is_lhu;
  wire        id_to_ex_idu_is_store = id_to_ex_bits.idu_bundle.is_store;
  wire        id_to_ex_idu_is_sb = id_to_ex_bits.idu_bundle.is_sb;
  wire        id_to_ex_idu_is_sh = id_to_ex_bits.idu_bundle.is_sh;
  wire        id_to_ex_idu_is_sw = id_to_ex_bits.idu_bundle.is_sw;
  wire        id_to_ex_idu_is_beq = id_to_ex_bits.idu_bundle.is_beq;
  wire        id_to_ex_idu_is_bne = id_to_ex_bits.idu_bundle.is_bne;
  wire        id_to_ex_idu_is_blt = id_to_ex_bits.idu_bundle.is_blt;
  wire        id_to_ex_idu_is_bge = id_to_ex_bits.idu_bundle.is_bge;
  wire        id_to_ex_idu_is_bltu = id_to_ex_bits.idu_bundle.is_bltu;
  wire        id_to_ex_idu_is_bgeu = id_to_ex_bits.idu_bundle.is_bgeu;
  wire        id_to_ex_idu_is_lui = id_to_ex_bits.idu_bundle.is_lui;
  wire        id_to_ex_idu_is_auipc = id_to_ex_bits.idu_bundle.is_auipc;
  wire        id_to_ex_idu_is_jal = id_to_ex_bits.idu_bundle.is_jal;
  wire        id_to_ex_idu_is_jalr = id_to_ex_bits.idu_bundle.is_jalr;
  wire        id_to_ex_idu_is_csrrs = id_to_ex_bits.idu_bundle.is_csrrs;
  wire        id_to_ex_idu_is_csrrw = id_to_ex_bits.idu_bundle.is_csrrw;
  wire        id_to_ex_idu_is_ecall = id_to_ex_bits.idu_bundle.is_ecall;
  wire        id_to_ex_idu_is_mret = id_to_ex_bits.idu_bundle.is_mret;
  wire        id_to_ex_idu_is_fence_i = id_to_ex_bits.idu_bundle.is_fence_i;
  wire        id_to_ex_idu_is_ebreak = id_to_ex_bits.idu_bundle.is_ebreak;
  wire        id_to_ex_idu_illegal_inst = id_to_ex_bits.idu_bundle.illegal_inst;

  // EX -> LS 内的译码 bundle
  wire [31:0] ex_to_ls_idu_imm = ex_to_ls_bits.idu_bundle.imm;
  wire        ex_to_ls_idu_is_add = ex_to_ls_bits.idu_bundle.is_add;
  wire        ex_to_ls_idu_is_sub = ex_to_ls_bits.idu_bundle.is_sub;
  wire        ex_to_ls_idu_is_sll = ex_to_ls_bits.idu_bundle.is_sll;
  wire        ex_to_ls_idu_is_slt = ex_to_ls_bits.idu_bundle.is_slt;
  wire        ex_to_ls_idu_is_sltu = ex_to_ls_bits.idu_bundle.is_sltu;
  wire        ex_to_ls_idu_is_xor = ex_to_ls_bits.idu_bundle.is_xor;
  wire        ex_to_ls_idu_is_srl = ex_to_ls_bits.idu_bundle.is_srl;
  wire        ex_to_ls_idu_is_sra = ex_to_ls_bits.idu_bundle.is_sra;
  wire        ex_to_ls_idu_is_or = ex_to_ls_bits.idu_bundle.is_or;
  wire        ex_to_ls_idu_is_and = ex_to_ls_bits.idu_bundle.is_and;
  wire        ex_to_ls_idu_is_addi = ex_to_ls_bits.idu_bundle.is_addi;
  wire        ex_to_ls_idu_is_slli = ex_to_ls_bits.idu_bundle.is_slli;
  wire        ex_to_ls_idu_is_slti = ex_to_ls_bits.idu_bundle.is_slti;
  wire        ex_to_ls_idu_is_sltiu = ex_to_ls_bits.idu_bundle.is_sltiu;
  wire        ex_to_ls_idu_is_xori = ex_to_ls_bits.idu_bundle.is_xori;
  wire        ex_to_ls_idu_is_srli = ex_to_ls_bits.idu_bundle.is_srli;
  wire        ex_to_ls_idu_is_srai = ex_to_ls_bits.idu_bundle.is_srai;
  wire        ex_to_ls_idu_is_ori = ex_to_ls_bits.idu_bundle.is_ori;
  wire        ex_to_ls_idu_is_andi = ex_to_ls_bits.idu_bundle.is_andi;
  wire        ex_to_ls_idu_is_load = ex_to_ls_bits.idu_bundle.is_load;
  wire        ex_to_ls_idu_is_lb = ex_to_ls_bits.idu_bundle.is_lb;
  wire        ex_to_ls_idu_is_lh = ex_to_ls_bits.idu_bundle.is_lh;
  wire        ex_to_ls_idu_is_lw = ex_to_ls_bits.idu_bundle.is_lw;
  wire        ex_to_ls_idu_is_lbu = ex_to_ls_bits.idu_bundle.is_lbu;
  wire        ex_to_ls_idu_is_lhu = ex_to_ls_bits.idu_bundle.is_lhu;
  wire        ex_to_ls_idu_is_store = ex_to_ls_bits.idu_bundle.is_store;
  wire        ex_to_ls_idu_is_sb = ex_to_ls_bits.idu_bundle.is_sb;
  wire        ex_to_ls_idu_is_sh = ex_to_ls_bits.idu_bundle.is_sh;
  wire        ex_to_ls_idu_is_sw = ex_to_ls_bits.idu_bundle.is_sw;
  wire        ex_to_ls_idu_is_beq = ex_to_ls_bits.idu_bundle.is_beq;
  wire        ex_to_ls_idu_is_bne = ex_to_ls_bits.idu_bundle.is_bne;
  wire        ex_to_ls_idu_is_blt = ex_to_ls_bits.idu_bundle.is_blt;
  wire        ex_to_ls_idu_is_bge = ex_to_ls_bits.idu_bundle.is_bge;
  wire        ex_to_ls_idu_is_bltu = ex_to_ls_bits.idu_bundle.is_bltu;
  wire        ex_to_ls_idu_is_bgeu = ex_to_ls_bits.idu_bundle.is_bgeu;
  wire        ex_to_ls_idu_is_lui = ex_to_ls_bits.idu_bundle.is_lui;
  wire        ex_to_ls_idu_is_auipc = ex_to_ls_bits.idu_bundle.is_auipc;
  wire        ex_to_ls_idu_is_jal = ex_to_ls_bits.idu_bundle.is_jal;
  wire        ex_to_ls_idu_is_jalr = ex_to_ls_bits.idu_bundle.is_jalr;
  wire        ex_to_ls_idu_is_csrrs = ex_to_ls_bits.idu_bundle.is_csrrs;
  wire        ex_to_ls_idu_is_csrrw = ex_to_ls_bits.idu_bundle.is_csrrw;
  wire        ex_to_ls_idu_is_ecall = ex_to_ls_bits.idu_bundle.is_ecall;
  wire        ex_to_ls_idu_is_mret = ex_to_ls_bits.idu_bundle.is_mret;
  wire        ex_to_ls_idu_is_fence_i = ex_to_ls_bits.idu_bundle.is_fence_i;
  wire        ex_to_ls_idu_is_ebreak = ex_to_ls_bits.idu_bundle.is_ebreak;
  wire        ex_to_ls_idu_illegal_inst = ex_to_ls_bits.idu_bundle.illegal_inst;

  // LS -> WB 内的译码 bundle
  wire [31:0] ls_to_wb_idu_imm = ls_to_wb_bits.idu_bundle.imm;
  wire        ls_to_wb_idu_is_add = ls_to_wb_bits.idu_bundle.is_add;
  wire        ls_to_wb_idu_is_sub = ls_to_wb_bits.idu_bundle.is_sub;
  wire        ls_to_wb_idu_is_sll = ls_to_wb_bits.idu_bundle.is_sll;
  wire        ls_to_wb_idu_is_slt = ls_to_wb_bits.idu_bundle.is_slt;
  wire        ls_to_wb_idu_is_sltu = ls_to_wb_bits.idu_bundle.is_sltu;
  wire        ls_to_wb_idu_is_xor = ls_to_wb_bits.idu_bundle.is_xor;
  wire        ls_to_wb_idu_is_srl = ls_to_wb_bits.idu_bundle.is_srl;
  wire        ls_to_wb_idu_is_sra = ls_to_wb_bits.idu_bundle.is_sra;
  wire        ls_to_wb_idu_is_or = ls_to_wb_bits.idu_bundle.is_or;
  wire        ls_to_wb_idu_is_and = ls_to_wb_bits.idu_bundle.is_and;
  wire        ls_to_wb_idu_is_addi = ls_to_wb_bits.idu_bundle.is_addi;
  wire        ls_to_wb_idu_is_slli = ls_to_wb_bits.idu_bundle.is_slli;
  wire        ls_to_wb_idu_is_slti = ls_to_wb_bits.idu_bundle.is_slti;
  wire        ls_to_wb_idu_is_sltiu = ls_to_wb_bits.idu_bundle.is_sltiu;
  wire        ls_to_wb_idu_is_xori = ls_to_wb_bits.idu_bundle.is_xori;
  wire        ls_to_wb_idu_is_srli = ls_to_wb_bits.idu_bundle.is_srli;
  wire        ls_to_wb_idu_is_srai = ls_to_wb_bits.idu_bundle.is_srai;
  wire        ls_to_wb_idu_is_ori = ls_to_wb_bits.idu_bundle.is_ori;
  wire        ls_to_wb_idu_is_andi = ls_to_wb_bits.idu_bundle.is_andi;
  wire        ls_to_wb_idu_is_load = ls_to_wb_bits.idu_bundle.is_load;
  wire        ls_to_wb_idu_is_lb = ls_to_wb_bits.idu_bundle.is_lb;
  wire        ls_to_wb_idu_is_lh = ls_to_wb_bits.idu_bundle.is_lh;
  wire        ls_to_wb_idu_is_lw = ls_to_wb_bits.idu_bundle.is_lw;
  wire        ls_to_wb_idu_is_lbu = ls_to_wb_bits.idu_bundle.is_lbu;
  wire        ls_to_wb_idu_is_lhu = ls_to_wb_bits.idu_bundle.is_lhu;
  wire        ls_to_wb_idu_is_store = ls_to_wb_bits.idu_bundle.is_store;
  wire        ls_to_wb_idu_is_sb = ls_to_wb_bits.idu_bundle.is_sb;
  wire        ls_to_wb_idu_is_sh = ls_to_wb_bits.idu_bundle.is_sh;
  wire        ls_to_wb_idu_is_sw = ls_to_wb_bits.idu_bundle.is_sw;
  wire        ls_to_wb_idu_is_beq = ls_to_wb_bits.idu_bundle.is_beq;
  wire        ls_to_wb_idu_is_bne = ls_to_wb_bits.idu_bundle.is_bne;
  wire        ls_to_wb_idu_is_blt = ls_to_wb_bits.idu_bundle.is_blt;
  wire        ls_to_wb_idu_is_bge = ls_to_wb_bits.idu_bundle.is_bge;
  wire        ls_to_wb_idu_is_bltu = ls_to_wb_bits.idu_bundle.is_bltu;
  wire        ls_to_wb_idu_is_bgeu = ls_to_wb_bits.idu_bundle.is_bgeu;
  wire        ls_to_wb_idu_is_lui = ls_to_wb_bits.idu_bundle.is_lui;
  wire        ls_to_wb_idu_is_auipc = ls_to_wb_bits.idu_bundle.is_auipc;
  wire        ls_to_wb_idu_is_jal = ls_to_wb_bits.idu_bundle.is_jal;
  wire        ls_to_wb_idu_is_jalr = ls_to_wb_bits.idu_bundle.is_jalr;
  wire        ls_to_wb_idu_is_csrrs = ls_to_wb_bits.idu_bundle.is_csrrs;
  wire        ls_to_wb_idu_is_csrrw = ls_to_wb_bits.idu_bundle.is_csrrw;
  wire        ls_to_wb_idu_is_ecall = ls_to_wb_bits.idu_bundle.is_ecall;
  wire        ls_to_wb_idu_is_mret = ls_to_wb_bits.idu_bundle.is_mret;
  wire        ls_to_wb_idu_is_fence_i = ls_to_wb_bits.idu_bundle.is_fence_i;
  wire        ls_to_wb_idu_is_ebreak = ls_to_wb_bits.idu_bundle.is_ebreak;
  wire        ls_to_wb_idu_illegal_inst = ls_to_wb_bits.idu_bundle.illegal_inst;

  // ------------------------------------------------------------ 统计 ---
`ifdef RTL_STATISTICS
  // STA_* 仅用于统计；关闭统计后不声明。
  // 统计专用握手副本；公共握手继续供波形、Trace 和仿真观察使用。
  wire STA_if_to_id_fire = if_to_id_fire;
  wire STA_id_to_ex_fire = id_to_ex_fire;
  wire STA_ex_to_ls_fire = ex_to_ls_fire;
  wire STA_ls_to_wb_fire = ls_to_wb_fire;

  // BPU 统计：JALR 按默认不跳转口径计入，但不训练 BPU。
  wire STA_bpu_predict_eval =
      STA_ex_to_ls_fire &&
      !id_to_ex_bits.exception.valid &&
      (inst_is_branch(id_to_ex_bits.idu_bundle) ||
       id_to_ex_bits.idu_bundle.is_jal ||
       id_to_ex_bits.idu_bundle.is_jalr);
  wire STA_bpu_predict_btb_hit =
      STA_bpu_predict_eval && id_to_ex_bits.bpu_hit;
  wire STA_bpu_predict_correct =
      STA_bpu_predict_eval && !ex_redirect_valid;
  wire STA_bpu_predict_is_branch =
      STA_bpu_predict_eval && inst_is_branch(id_to_ex_bits.idu_bundle);
  wire STA_bpu_predict_is_jal =
      STA_bpu_predict_eval && id_to_ex_bits.idu_bundle.is_jal;
  wire STA_bpu_predict_is_jalr =
      STA_bpu_predict_eval && id_to_ex_bits.idu_bundle.is_jalr;

  wire [2:0] STA_if_no_send_reason =
      redirect_valid ? `ysyx_25110284_STAGE_REASON_REDIRECT :
      !if_to_id_valid ? `ysyx_25110284_STAGE_REASON_MEMORY :
      (id_hazard || ex_to_id_stall) ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] STA_id_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      redirect_valid ? `ysyx_25110284_STAGE_REASON_REDIRECT :
      !if_to_id_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      id_hazard ? `ysyx_25110284_STAGE_REASON_HAZARD :
      !id_to_ex_free ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] STA_ex_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      !id_to_ex_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      !ex_to_ls_free ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] STA_ls_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      !ex_to_ls_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      ls_to_ex_stall ? `ysyx_25110284_STAGE_REASON_MEMORY :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [63:0] STA_if_stats_no_input, STA_if_stats_redirect;
  wire [63:0] STA_if_stats_exception, STA_if_stats_hazard;
  wire [63:0] STA_if_stats_downstream, STA_if_stats_memory, STA_if_stats_other;

  wire [63:0] STA_id_stats_no_input, STA_id_stats_redirect;
  wire [63:0] STA_id_stats_exception, STA_id_stats_hazard;
  wire [63:0] STA_id_stats_downstream, STA_id_stats_memory, STA_id_stats_other;

  wire [63:0] STA_ex_stats_no_input, STA_ex_stats_redirect;
  wire [63:0] STA_ex_stats_exception, STA_ex_stats_hazard;
  wire [63:0] STA_ex_stats_downstream, STA_ex_stats_memory, STA_ex_stats_other;

  wire [63:0] STA_ls_stats_no_input, STA_ls_stats_redirect;
  wire [63:0] STA_ls_stats_exception, STA_ls_stats_hazard;
  wire [63:0] STA_ls_stats_downstream, STA_ls_stats_memory, STA_ls_stats_other;

  ysyx_25110284_StageStats if_stage_stats (
    .clk(clock),
    .rst(reset),
    .STA_stage_fire(STA_if_to_id_fire),
    .STA_no_send_reason(STA_if_no_send_reason),
    .STA_no_input_cycles(STA_if_stats_no_input),
    .STA_redirect_cycles(STA_if_stats_redirect),
    .STA_exception_cycles(STA_if_stats_exception),
    .STA_hazard_cycles(STA_if_stats_hazard),
    .STA_downstream_stall_cycles(STA_if_stats_downstream),
    .STA_memory_wait_cycles(STA_if_stats_memory),
    .STA_other_cycles(STA_if_stats_other)
  );

  ysyx_25110284_StageStats id_stage_stats (
    .clk(clock),
    .rst(reset),
    .STA_stage_fire(STA_id_to_ex_fire),
    .STA_no_send_reason(STA_id_no_send_reason),
    .STA_no_input_cycles(STA_id_stats_no_input),
    .STA_redirect_cycles(STA_id_stats_redirect),
    .STA_exception_cycles(STA_id_stats_exception),
    .STA_hazard_cycles(STA_id_stats_hazard),
    .STA_downstream_stall_cycles(STA_id_stats_downstream),
    .STA_memory_wait_cycles(STA_id_stats_memory),
    .STA_other_cycles(STA_id_stats_other)
  );

  ysyx_25110284_StageStats ex_stage_stats (
    .clk(clock),
    .rst(reset),
    .STA_stage_fire(STA_ex_to_ls_fire),
    .STA_no_send_reason(STA_ex_no_send_reason),
    .STA_no_input_cycles(STA_ex_stats_no_input),
    .STA_redirect_cycles(STA_ex_stats_redirect),
    .STA_exception_cycles(STA_ex_stats_exception),
    .STA_hazard_cycles(STA_ex_stats_hazard),
    .STA_downstream_stall_cycles(STA_ex_stats_downstream),
    .STA_memory_wait_cycles(STA_ex_stats_memory),
    .STA_other_cycles(STA_ex_stats_other)
  );

  ysyx_25110284_StageStats ls_stage_stats (
    .clk(clock),
    .rst(reset),
    .STA_stage_fire(STA_ls_to_wb_fire),
    .STA_no_send_reason(STA_ls_no_send_reason),
    .STA_no_input_cycles(STA_ls_stats_no_input),
    .STA_redirect_cycles(STA_ls_stats_redirect),
    .STA_exception_cycles(STA_ls_stats_exception),
    .STA_hazard_cycles(STA_ls_stats_hazard),
    .STA_downstream_stall_cycles(STA_ls_stats_downstream),
    .STA_memory_wait_cycles(STA_ls_stats_memory),
    .STA_other_cycles(STA_ls_stats_other)
  );
`endif
`endif

`ifdef NPC_TARGET
  assign sim_halt =
      ls_to_wb_valid &&
      ls_to_wb_bits.idu_bundle.is_ebreak &&
      (mtvec_data == 32'b0);
  assign sim_halt_code = ebreak_code;
`endif

endmodule
