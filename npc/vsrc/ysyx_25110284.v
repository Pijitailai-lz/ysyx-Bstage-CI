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

  // ---------------------------------------------------------------- ID ---
  inst_decode_bundle_t idu_bundle;
  wire [31:0] id_rs1_data;
  wire [31:0] id_rs2_data;
  wire        id_hazard;

  wire                id_to_ex_valid;
  wire                ex_to_id_stall;
  id_to_ex_bundle_t   id_to_ex_bits;

  // ---------------------------------------------------------------- EX ---
  wire redirect_valid;
  wire [31:0] redirect_target;
  wire fence_icache_flush;

  wire                ex_to_ls_valid;
  wire                ls_to_ex_stall;
  ex_to_ls_bundle_t  ex_to_ls_bits;

  // ---------------------------------------------------------------- LS ---
  wire                ls_to_wb_valid;
  ls_to_wb_bundle_t  ls_to_wb_bits;

  // ---------------------------------------------------------------- WB ---
  wire [31:0] wb_write_data;
  wire        wb_write_en;
  wire [31:0] wb_CSR_wdata;
  wire        wb_CSR_en;

  // --------------------------------------------------------------- CSR ---
  wire [31:0] CSR_rdata;
  wire [31:0] mtvec_data;
  wire [31:0] mepc_data;

  // ================================================================ 统计 ===
`ifndef YOSYS
  wire [31:0] pc, inst, next_pc, fetch_pc;
  wire [63:0] commit_fetch_cycle;
  wire        ls_ren, ls_wen;
  wire [31:0] alu_result;
  wire        inst_valid, illegal_inst;
  wire [31:0] ebreak_code;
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
  assign next_pc    = ls_to_wb_bits.next_pc;
  assign alu_result = ls_to_wb_bits.alu_result;
  assign commit_fetch_cycle = ls_to_wb_bits.fetch_cycle;
  assign illegal_inst = ls_to_wb_bits.idu_bundle.illegal_inst;
  assign ls_ren      = ls_to_wb_bits.idu_bundle.is_load;
  assign ls_wen      = ls_to_wb_bits.idu_bundle.is_store;
`ifdef NPC_TARGET
  assign lsu_axi_addr =
      (lsu_complete == 2'd2) ? lsu_m2s.awaddr : lsu_m2s.araddr;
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
    .axi_m2s(ifu_m2s),
    .axi_s2m(ifu_s2m)
`ifndef YOSYS
    ,
    .fetch_pc(fetch_pc),
    .observe_status(ifu_observe_status),
    .observe_cache_result(ifu_cache_result),
    .observe_miss_wait(ifu_miss_wait)
`endif
  );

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
    .rdata1(id_rs1_data),
    .rdata2(id_rs2_data)
`ifndef YOSYS
    , .rdata10(ebreak_code)
`endif
  );

  // 当前不做数据前递，依赖在途写寄存器时冻结 ID。
  //当前 IF/ID 指令的 rs1/rs2 编号
  wire [3:0] if_to_id_rs1 = if_to_id_bits.inst[18:15];
  wire [3:0] if_to_id_rs2 = if_to_id_bits.inst[23:20];

  //当前指令是否真的使用 rs1/rs2
  wire id_uses_rs1 = ysyx_inst_uses_rs1(idu_bundle);
  wire id_uses_rs2 = ysyx_inst_uses_rs2(idu_bundle);

  //是否写rd
  wire id_to_ex_writes_rd =
      id_to_ex_valid && ysyx_inst_writes_rd(id_to_ex_bits.idu_bundle) &&
      (id_to_ex_bits.rd[3:0] != 4'd0);
  wire ex_to_ls_writes_rd =
      ex_to_ls_valid && ysyx_inst_writes_rd(ex_to_ls_bits.idu_bundle) &&
      (ex_to_ls_bits.rd[3:0] != 4'd0);
  wire ls_to_wb_writes_rd =
      ls_to_wb_valid && ysyx_inst_writes_rd(ls_to_wb_bits.idu_bundle) &&
      (ls_to_wb_bits.rd[3:0] != 4'd0);

  //数据冒险：
  wire data_hazard =
      if_to_id_valid && //有一条有效指令
      ((id_uses_rs1 && (if_to_id_rs1 != 4'd0) && //使用 rs1
        //检查 ID/EX、EX/LS、LS/WB 是否写入相同的寄存器
        ((id_to_ex_writes_rd  && (id_to_ex_bits.rd[3:0]  == if_to_id_rs1)) ||
         (ex_to_ls_writes_rd && (ex_to_ls_bits.rd[3:0] == if_to_id_rs1)) ||
         (ls_to_wb_writes_rd && (ls_to_wb_bits.rd[3:0] == if_to_id_rs1)))) ||
       (id_uses_rs2 && (if_to_id_rs2 != 4'd0) &&
        ((id_to_ex_writes_rd  && (id_to_ex_bits.rd[3:0]  == if_to_id_rs2)) ||
         (ex_to_ls_writes_rd && (ex_to_ls_bits.rd[3:0] == if_to_id_rs2)) ||
         (ls_to_wb_writes_rd && (ls_to_wb_bits.rd[3:0] == if_to_id_rs2)))));

  wire csr_hazard =
      if_to_id_valid && ysyx_inst_is_csr(idu_bundle) &&
      ((id_to_ex_valid  && ysyx_inst_is_csr(id_to_ex_bits.idu_bundle)) ||
       (ex_to_ls_valid  && ysyx_inst_is_csr(ex_to_ls_bits.idu_bundle)) ||
       (ls_to_wb_valid && ysyx_inst_is_csr(ls_to_wb_bits.idu_bundle)));

  assign id_hazard = data_hazard || csr_hazard;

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
    .id_to_ex_bits(id_to_ex_bits),
    .ls_to_ex_stall(ls_to_ex_stall),
    .ex_to_ls_valid(ex_to_ls_valid),
    .ex_to_ls_bits(ex_to_ls_bits),
    .CSR_rdata(CSR_rdata),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data),
    .redirect_valid(redirect_valid),
    .redirect_target(redirect_target),
    .fence_icache_flush(fence_icache_flush)
  );

  // ================================================================ LS ===
  ysyx_25110284_LSU lsu_inst (
    .clk(clock),
    .rst(reset),
    .ex_to_ls_valid(ex_to_ls_valid),
    .ls_to_ex_stall(ls_to_ex_stall),
    .ex_to_ls_bits(ex_to_ls_bits),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_bits(ls_to_wb_bits)
`ifndef YOSYS
    ,
    .pc(ex_to_ls_bits.pc),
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
    .id_to_ex_valid(id_to_ex_valid),
    .id_to_ex_addr(id_to_ex_bits.inst[31:20]),
    .rdata(CSR_rdata),
    .ls_to_wb_valid(ls_to_wb_valid),
    .ls_to_wb_pc(ls_to_wb_bits.pc),
    .ls_to_wb_addr(ls_to_wb_bits.inst[31:20]),
    .ls_to_wb_en(wb_CSR_en),
    .ls_to_wb_wdata(wb_CSR_wdata),
    .ls_to_wb_bundle(ls_to_wb_bits.idu_bundle),
    .mtvec_data(mtvec_data),
    .mepc_data(mepc_data)
  );

endmodule
