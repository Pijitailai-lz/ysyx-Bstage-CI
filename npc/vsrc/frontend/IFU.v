`include "NPC_defines.v"

module ysyx_25110284_IFU #(
  parameter integer ICACHE_INDEX_BITS = 4,
  parameter integer ICACHE_BLOCK_BYTES = 16
) (
  input clk, input rst,
  input [31:0] next_pc,
  input lsu_stall,
  input icache_flush,
  output [31:0] inst, output [31:0] pc, output reg inst_valid,
`ifndef YOSYS
  output fetch_event, output icache_hit, output icache_miss,
  output icache_bypass, output icache_lookup, output icache_hit_resp,
  output icache_fill_resp, output icache_bypass_resp,
  output icache_miss_wait,
`endif
  output axi_m2s_bundle_t axi_m2s,
  input  axi_s2m_bundle_t axi_s2m
);

  reg [31:0] pc_r;
  reg [31:0] latch_data;     // 锁存的指令

  wire cache_req_ready;
  wire cache_resp_valid;
  wire [31:0] cache_resp_inst;

  assign pc = pc_r;
`ifndef YOSYS
  assign fetch_event = inst_valid & ~lsu_stall;
`endif

  assign inst = latch_data;

  ysyx_25110284_ICache #(
    .INDEX_BITS(ICACHE_INDEX_BITS),
    .BLOCK_BYTES(ICACHE_BLOCK_BYTES)
  ) cache (
    .clk(clk),
    .rst(rst),
    .flush(icache_flush),
    .req_valid(!inst_valid),
    .req_ready(cache_req_ready),
    .req_addr(pc_r),
    .resp_valid(cache_resp_valid),
    .resp_ready(!inst_valid),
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

  always @(posedge clk or posedge rst) begin
    if (rst) begin

`ifdef NPC_TARGET
      pc_r <= 32'h80000000;
`elsif SOC_TARGET
      pc_r <= 32'h30000000;
`endif
      inst_valid <= 1'b0;
      latch_data <= 32'b0;
    end else begin
      if (cache_resp_valid && !inst_valid) begin
        latch_data <= cache_resp_inst;
        inst_valid <= 1'b1;
      end

      if (inst_valid && !lsu_stall) begin
        pc_r <= next_pc;
        inst_valid <= 1'b0;
      end
    end
  end
endmodule
