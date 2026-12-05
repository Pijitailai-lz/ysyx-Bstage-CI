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

  wire [31:0] ebreak_code;

`ifndef YOSYS
  // 仅供仿真波形观察，不参与模块连接和综合。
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
`endif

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
`ifdef CONFIG_STATISTICS
    ,
    .fetch_pc(fetch_pc),
    .observe_status(ifu_observe_status),
    .observe_cache_result(ifu_cache_result),
    .observe_miss_wait(ifu_miss_wait)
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
    .ls_to_wb_bits(ls_to_wb_bits)
`ifdef CONFIG_STATISTICS
    ,
    .observe_access_type(lsu_access_type),
    .observe_complete(lsu_complete),
    .observe_stalled(lsu_stalled)
`ifdef NPC_TARGET
    ,
    .ls_wdata(ls_wdata),
    .ls_wmask(ls_wmask)
`endif
`endif
    ,
    .axi_m2s(lsu_m2s),
    .axi_s2m(lsu_s2m)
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

  // ============================================================ 统计 ===
`ifdef CONFIG_STATISTICS
  wire if_to_id_fire =
      if_to_id_valid && !id_to_if_stall;
  wire id_to_ex_free =
      !id_to_ex_valid || !ex_to_id_stall;
  wire id_to_ex_fire =
      if_to_id_valid && !id_hazard && !redirect_valid && id_to_ex_free;
  wire ex_to_ls_free =
      !ex_to_ls_valid || !ls_to_ex_stall;
  wire ex_to_ls_fire =
      id_to_ex_valid && !exception_valid && ex_to_ls_free;
  wire ls_to_wb_fire =
      ex_to_ls_valid && !ls_to_ex_stall && !exception_valid;

  //BPU 统计：JALR 按默认不跳转口径计入，但不训练 BPU。
  wire bpu_predict_eval =
      ex_to_ls_fire &&
      !id_to_ex_bits.exception.valid &&
      (inst_is_branch(id_to_ex_bits.idu_bundle) ||
       id_to_ex_bits.idu_bundle.is_jal ||
       id_to_ex_bits.idu_bundle.is_jalr);
  wire bpu_predict_btb_hit =
      bpu_predict_eval && id_to_ex_bits.bpu_hit;
  wire bpu_predict_correct =
      bpu_predict_eval && !ex_redirect_valid;
  wire bpu_predict_is_branch =
      bpu_predict_eval && inst_is_branch(id_to_ex_bits.idu_bundle);
  wire bpu_predict_is_jal =
      bpu_predict_eval && id_to_ex_bits.idu_bundle.is_jal;
  wire bpu_predict_is_jalr =
      bpu_predict_eval && id_to_ex_bits.idu_bundle.is_jalr;

  wire [2:0] if_no_send_reason =
      redirect_valid ? `ysyx_25110284_STAGE_REASON_REDIRECT :
      !if_to_id_valid ? `ysyx_25110284_STAGE_REASON_MEMORY :
      (id_hazard || ex_to_id_stall) ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] id_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      redirect_valid ? `ysyx_25110284_STAGE_REASON_REDIRECT :
      !if_to_id_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      id_hazard ? `ysyx_25110284_STAGE_REASON_HAZARD :
      !id_to_ex_free ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] ex_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      !id_to_ex_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      !ex_to_ls_free ? `ysyx_25110284_STAGE_REASON_DOWNSTREAM :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [2:0] ls_no_send_reason =
      exception_valid ? `ysyx_25110284_STAGE_REASON_EXCEPTION :
      !ex_to_ls_valid ? `ysyx_25110284_STAGE_REASON_NO_INPUT :
      ls_to_ex_stall ? `ysyx_25110284_STAGE_REASON_MEMORY :
      `ysyx_25110284_STAGE_REASON_OTHER;

  wire [63:0] if_stats_no_input, if_stats_redirect;
  wire [63:0] if_stats_exception, if_stats_hazard;
  wire [63:0] if_stats_downstream, if_stats_memory, if_stats_other;

  wire [63:0] id_stats_no_input, id_stats_redirect;
  wire [63:0] id_stats_exception, id_stats_hazard;
  wire [63:0] id_stats_downstream, id_stats_memory, id_stats_other;

  wire [63:0] ex_stats_no_input, ex_stats_redirect;
  wire [63:0] ex_stats_exception, ex_stats_hazard;
  wire [63:0] ex_stats_downstream, ex_stats_memory, ex_stats_other;

  wire [63:0] ls_stats_no_input, ls_stats_redirect;
  wire [63:0] ls_stats_exception, ls_stats_hazard;
  wire [63:0] ls_stats_downstream, ls_stats_memory, ls_stats_other;

  ysyx_25110284_StageStats if_stage_stats (
    .clk(clock),
    .rst(reset),
    .stage_fire(if_to_id_fire),
    .no_send_reason(if_no_send_reason),
    .no_input_cycles(if_stats_no_input),
    .redirect_cycles(if_stats_redirect),
    .exception_cycles(if_stats_exception),
    .hazard_cycles(if_stats_hazard),
    .downstream_stall_cycles(if_stats_downstream),
    .memory_wait_cycles(if_stats_memory),
    .other_cycles(if_stats_other)
  );

  ysyx_25110284_StageStats id_stage_stats (
    .clk(clock),
    .rst(reset),
    .stage_fire(id_to_ex_fire),
    .no_send_reason(id_no_send_reason),
    .no_input_cycles(id_stats_no_input),
    .redirect_cycles(id_stats_redirect),
    .exception_cycles(id_stats_exception),
    .hazard_cycles(id_stats_hazard),
    .downstream_stall_cycles(id_stats_downstream),
    .memory_wait_cycles(id_stats_memory),
    .other_cycles(id_stats_other)
  );

  ysyx_25110284_StageStats ex_stage_stats (
    .clk(clock),
    .rst(reset),
    .stage_fire(ex_to_ls_fire),
    .no_send_reason(ex_no_send_reason),
    .no_input_cycles(ex_stats_no_input),
    .redirect_cycles(ex_stats_redirect),
    .exception_cycles(ex_stats_exception),
    .hazard_cycles(ex_stats_hazard),
    .downstream_stall_cycles(ex_stats_downstream),
    .memory_wait_cycles(ex_stats_memory),
    .other_cycles(ex_stats_other)
  );

  ysyx_25110284_StageStats ls_stage_stats (
    .clk(clock),
    .rst(reset),
    .stage_fire(ls_to_wb_fire),
    .no_send_reason(ls_no_send_reason),
    .no_input_cycles(ls_stats_no_input),
    .redirect_cycles(ls_stats_redirect),
    .exception_cycles(ls_stats_exception),
    .hazard_cycles(ls_stats_hazard),
    .downstream_stall_cycles(ls_stats_downstream),
    .memory_wait_cycles(ls_stats_memory),
    .other_cycles(ls_stats_other)
  );
`endif

`ifndef YOSYS
  wire [31:0] pc, inst, next_pc, fetch_pc;
  wire [63:0] commit_fetch_cycle;
  wire        ls_ren, ls_wen;
  wire [31:0] alu_result;
  wire        inst_valid, illegal_inst;
  wire  [3:0] ifu_observe_status;
  wire  [1:0] ifu_cache_result;
  wire        ifu_miss_wait;
  wire  [1:0] lsu_access_type;
  wire  [1:0] lsu_complete;
  wire        lsu_stalled;
`ifdef NPC_TARGET
  wire [31:0] ls_wdata, lsu_axi_addr;
  wire  [3:0] ls_wmask;
`endif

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
`ifdef NPC_TARGET
  assign lsu_axi_addr =
      (lsu_complete == 2'd2) ? lsu_m2s.awaddr : lsu_m2s.araddr;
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
