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
  output fetch_event, output fetch_stalled,
  output icache_hit, output icache_miss,
  output icache_bypass, output icache_lookup, output icache_hit_resp,
  output icache_fill_resp, output icache_bypass_resp,
  output icache_miss_wait,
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

  assign fetch_pc = pc_r;
  assign fetch_bits.pc = pc_r;
  assign fetch_bits.inst = latch_data;
`ifndef YOSYS
  assign fetch_bits.fetch_cycle = fetch_start_cycle;
`endif
`ifndef YOSYS
  assign fetch_event = fetch_fire;
  assign fetch_stalled = fetch_valid && !fetch_ready;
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
    .hit_event(icache_hit),
    .miss_event(icache_miss),
    .bypass_event(icache_bypass),
    .lookup_phase(icache_lookup),
    .hit_resp_phase(icache_hit_resp),
    .fill_resp_phase(icache_fill_resp),
    .bypass_resp_phase(icache_bypass_resp),
    .miss_wait_phase(icache_miss_wait),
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
