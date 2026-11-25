`include "NPC_defines.v"

module ysyx_25110284_IFU #(
  parameter integer ICACHE_INDEX_BITS = 4,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input clk, input rst,
  input redirect_valid,
  input [31:0] redirect_target,
  input icache_flush,
  input  id_ready,
  output id_valid,
  output if_to_id_bundle_t id_bits,
  output [31:0] fetch_pc,
`ifndef YOSYS
  output reg [3:0] observe_status,      //统计
  output [1:0] observe_cache_result,    //统计
  output       observe_miss_wait,       //统计
`endif
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m
);

  reg [31:0] pc_r;
  reg [31:0] latch_data;     // 锁存的指令
  reg inst_valid_r;
`ifndef YOSYS
  reg [63:0] sim_cycle;
  reg [63:0] fetch_start_cycle;
`endif

  wire cache_req_ready;
  wire cache_resp_valid;
  wire [31:0] cache_resp_inst;
  if_to_id_bundle_t fetch_bits;
  wire fetch_valid = inst_valid_r;
  wire fetch_ready;
  wire fetch_fire = fetch_valid && fetch_ready;
`ifndef YOSYS
  wire cache_hit_event;                //统计
  wire cache_miss_event;               //统计
  wire cache_bypass_event;             //统计
  wire cache_lookup_phase;             //统计
  wire cache_hit_resp_phase;           //统计
  wire cache_fill_resp_phase;          //统计
  wire cache_bypass_resp_phase;        //统计
  wire cache_miss_wait_phase;          //统计

  localparam [3:0] OBS_FETCH       = 4'd0; //统计
  localparam [3:0] OBS_STALL       = 4'd1; //统计
  localparam [3:0] OBS_AR_WAIT     = 4'd2; //统计
  localparam [3:0] OBS_R_WAIT      = 4'd3; //统计
  localparam [3:0] OBS_AR_FIRE     = 4'd4; //统计
  localparam [3:0] OBS_LOOKUP      = 4'd5; //统计
  localparam [3:0] OBS_HIT_RESP    = 4'd6; //统计
  localparam [3:0] OBS_FILL_RESP   = 4'd7; //统计
  localparam [3:0] OBS_BYPASS_RESP = 4'd8; //统计
  localparam [3:0] OBS_OTHER       = 4'd9; //统计
`endif

  assign fetch_pc = pc_r;
  assign fetch_bits.pc = pc_r;
  assign fetch_bits.inst = latch_data;
`ifndef YOSYS
  assign fetch_bits.fetch_cycle = fetch_start_cycle; //统计

  always @(*) begin
    observe_status = OBS_OTHER; //统计
    if (fetch_fire)
      observe_status = OBS_FETCH; //统计
    else if (fetch_valid && !fetch_ready)
      observe_status = OBS_STALL; //统计
    else if (axi_m2s.arvalid && !axi_s2m.arready)
      observe_status = OBS_AR_WAIT; //统计
    else if (axi_m2s.rready && !axi_s2m.rvalid)
      observe_status = OBS_R_WAIT; //统计
    else if (axi_m2s.arvalid && axi_s2m.arready)
      observe_status = OBS_AR_FIRE; //统计
    else if (cache_lookup_phase)
      observe_status = OBS_LOOKUP; //统计
    else if (cache_hit_resp_phase)
      observe_status = OBS_HIT_RESP; //统计
    else if (cache_fill_resp_phase)
      observe_status = OBS_FILL_RESP; //统计
    else if (cache_bypass_resp_phase)
      observe_status = OBS_BYPASS_RESP; //统计
  end

  assign observe_cache_result =
      cache_hit_event    ? 2'd1 : //统计
      cache_miss_event   ? 2'd2 : //统计
      cache_bypass_event ? 2'd3 : //统计
                           2'd0;  //统计
  assign observe_miss_wait = cache_miss_wait_phase; //统计
`endif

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
    .hit_event(cache_hit_event),                 //统计
    .miss_event(cache_miss_event),               //统计
    .bypass_event(cache_bypass_event),           //统计
    .lookup_phase(cache_lookup_phase),           //统计
    .hit_resp_phase(cache_hit_resp_phase),       //统计
    .fill_resp_phase(cache_fill_resp_phase),     //统计
    .bypass_resp_phase(cache_bypass_resp_phase), //统计
    .miss_wait_phase(cache_miss_wait_phase),     //统计
`endif
    .axi_m2s(axi_m2s),
    .axi_s2m(axi_s2m)
  );

  ysyx_25110284_IFtoID if_id_reg (
    .clk(clk),
    .rst(rst),
    .flush(redirect_valid),
    .up_valid(fetch_valid),
    .up_ready(fetch_ready),
    .up_bits(fetch_bits),
    .down_valid(id_valid),
    .down_ready(id_ready),
    .down_bits(id_bits)
  );

  always @(posedge clk or posedge rst) begin
    if (rst) begin

`ifdef NPC_TARGET
      pc_r <= 32'h80000000;
`elsif SOC_TARGET
      pc_r <= 32'h30000000;
`endif

      inst_valid_r <= 1'b0;
      latch_data <= 32'b0;
      
`ifndef YOSYS
      sim_cycle <= 64'b0;
      fetch_start_cycle <= 64'b0;
`endif
    end else if (redirect_valid) begin
`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
      fetch_start_cycle <= sim_cycle + 64'd1;
`endif
      pc_r <= redirect_target;
      inst_valid_r <= 1'b0;
    end else begin
`ifndef YOSYS
      sim_cycle <= sim_cycle + 64'd1;
`endif
      if (cache_resp_valid && !inst_valid_r) begin
        latch_data <= cache_resp_inst;
        inst_valid_r <= 1'b1;
      end

      if (fetch_fire) begin
        pc_r <= pc_r + 32'd4;
        inst_valid_r <= 1'b0;
`ifndef YOSYS
        fetch_start_cycle <= sim_cycle + 64'd1;
`endif
      end
    end
  end
endmodule
