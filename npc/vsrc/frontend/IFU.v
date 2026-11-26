`include "NPC_defines.v"

module ysyx_25110284_IFU #(
  parameter integer ICACHE_INDEX_BITS = 4,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input clk, input rst,

  //重定向
  input redirect_valid,
  input [31:0] redirect_target,

  //fence.i冲刷
  input icache_flush,

  //流水线控制信号
  input  id_to_if_stall,
  output reg if_to_id_valid,
  output var if_to_id_bundle_t if_to_id_bits,

`ifndef YOSYS
  output [31:0] fetch_pc,
  output reg [3:0] observe_status,
  output [1:0] observe_cache_result,
  output       observe_miss_wait,
`endif

  //总线接口
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m
);

  reg [31:0] pc_r;           // 当前取指地址
  reg [31:0] latch_data;     // 锁存的指令
  reg inst_valid_r;          // 锁存的指令是否有效

  //cache请求和响应
  wire cache_req_ready;
  wire cache_resp_valid;
  wire [31:0] cache_resp_inst;

  //流水寄存器握手
  wire fetch_valid = inst_valid_r;
  wire fetch_ready = !if_to_id_valid || !id_to_if_stall;
  wire fetch_fire = fetch_valid && fetch_ready;

  //流水寄存器数据
  if_to_id_bundle_t fetch_bits;
  assign fetch_bits.pc = pc_r;
  assign fetch_bits.inst = latch_data;

`ifndef YOSYS
  assign fetch_pc = pc_r;
  reg [63:0] sim_cycle;
  reg [63:0] fetch_start_cycle;

  wire cache_hit_event;
  wire cache_miss_event;
  wire cache_bypass_event;
  wire cache_lookup_phase;
  wire cache_hit_resp_phase;
  wire cache_fill_resp_phase;
  wire cache_bypass_resp_phase;
  wire cache_miss_wait_phase;

  localparam [3:0] OBS_FETCH       = 4'd0;
  localparam [3:0] OBS_STALL       = 4'd1;
  localparam [3:0] OBS_AR_WAIT     = 4'd2;
  localparam [3:0] OBS_R_WAIT      = 4'd3;
  localparam [3:0] OBS_AR_FIRE     = 4'd4;
  localparam [3:0] OBS_LOOKUP      = 4'd5;
  localparam [3:0] OBS_HIT_RESP    = 4'd6;
  localparam [3:0] OBS_FILL_RESP   = 4'd7;
  localparam [3:0] OBS_BYPASS_RESP = 4'd8;
  localparam [3:0] OBS_OTHER       = 4'd9;

  assign fetch_bits.fetch_cycle = fetch_start_cycle;

  always @(*) begin
    observe_status = OBS_OTHER;
    if (fetch_fire)
      observe_status = OBS_FETCH;
    else if (fetch_valid && !fetch_ready)
      observe_status = OBS_STALL;
    else if (axi_m2s.arvalid && !axi_s2m.arready)
      observe_status = OBS_AR_WAIT;
    else if (axi_m2s.rready && !axi_s2m.rvalid)
      observe_status = OBS_R_WAIT;
    else if (axi_m2s.arvalid && axi_s2m.arready)
      observe_status = OBS_AR_FIRE;
    else if (cache_lookup_phase)
      observe_status = OBS_LOOKUP;
    else if (cache_hit_resp_phase)
      observe_status = OBS_HIT_RESP;
    else if (cache_fill_resp_phase)
      observe_status = OBS_FILL_RESP;
    else if (cache_bypass_resp_phase)
      observe_status = OBS_BYPASS_RESP;
  end

  assign observe_cache_result =
      cache_hit_event    ? 2'd1 :
      cache_miss_event   ? 2'd2 :
      cache_bypass_event ? 2'd3 :
                           2'd0;
  assign observe_miss_wait = cache_miss_wait_phase;
`endif


  //取指逻辑
  always @(posedge clk or posedge rst) begin
    //复位
    if (rst) begin
      pc_r <= `PC_START;
      inst_valid_r <= 1'b0;
      latch_data <= 32'b0;

`ifndef YOSYS
      sim_cycle <= 64'b0;
      fetch_start_cycle <= 64'b0;
`endif

    //重定向
    end else if (redirect_valid) begin
      pc_r <= redirect_target;
      inst_valid_r <= 1'b0;

`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
      fetch_start_cycle <= sim_cycle + 64'd1;
`endif

    end else begin
`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
`endif
      //cache响应有效且当前没有锁存指令时，锁存指令并标记有效
      if (cache_resp_valid && !inst_valid_r) begin
        latch_data <= cache_resp_inst;
        inst_valid_r <= 1'b1;
      end
      //指令送入流水寄存器
      if (fetch_fire) begin
        pc_r <= pc_r + 32'd4;
        inst_valid_r <= 1'b0;

`ifndef YOSYS
        fetch_start_cycle <= sim_cycle + 64'd1;
`endif
      end
    end
  end

  //流水逻辑
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      if_to_id_valid <= 1'b0;
      if_to_id_bits  <= '0;
    end else if (redirect_valid) begin
      if_to_id_valid <= 1'b0;
    end else if (fetch_ready) begin
      if_to_id_valid <= fetch_valid;
      if (fetch_valid)
        if_to_id_bits <= fetch_bits;
    end
  end

  // 例化 ICache
  ysyx_25110284_ICache #(
    .INDEX_BITS(ICACHE_INDEX_BITS),
    .BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) cache (
    .clk(clk),
    .rst(rst),
    .flush(icache_flush),
    .cancel(redirect_valid),
    .req_valid(!inst_valid_r && !redirect_valid),
    .req_ready(cache_req_ready),
    .req_addr(pc_r),
    .resp_valid(cache_resp_valid),
    .resp_ready(!inst_valid_r && !redirect_valid),
    .resp_inst(cache_resp_inst),

`ifndef YOSYS
    .hit_event(cache_hit_event),
    .miss_event(cache_miss_event),
    .bypass_event(cache_bypass_event),
    .lookup_phase(cache_lookup_phase),
    .hit_resp_phase(cache_hit_resp_phase),
    .fill_resp_phase(cache_fill_resp_phase),
    .bypass_resp_phase(cache_bypass_resp_phase),
    .miss_wait_phase(cache_miss_wait_phase),
`endif

    .axi_m2s(axi_m2s),
    .axi_s2m(axi_s2m)
  );
endmodule
