`include "NPC_defines.v"

module ysyx_25110284_BPU (
  input clk,
  input rst,
  input flush,

  //IF阶段查询
  input  [31:0] lookup_pc,
  output        lookup_hit,
  output        lookup_predict_taken,
  output [31:0] lookup_target,

  //EX阶段静态更新
  input        update_valid,
  input [31:0] update_pc,
  input [31:0] update_target,
  input        update_predict_taken
);

  localparam integer INDEX_BITS = 4;
  localparam integer ENTRIES = 16;
  localparam integer TAG_BITS = 16;

  //BTB表项
  reg        valid [0:ENTRIES-1];
  reg [TAG_BITS-1:0] tag [0:ENTRIES-1];
  reg [20:0] target_offset [0:ENTRIES-1];
  reg        predict_taken [0:ENTRIES-1];

  //预测索引
  wire [INDEX_BITS-1:0] lookup_index = lookup_pc[5:2];
  //预测tag：将未参与索引的26位PC异或折叠成固定16位。
  wire [TAG_BITS-1:0] lookup_tag =
      {1'b0, lookup_pc[20:6]} ^
      {5'b0, lookup_pc[31:21]};
  //更新索引
  wire [INDEX_BITS-1:0] update_index = update_pc[5:2];
  //更新tag：使用与查询相同的折叠方式。
  wire [TAG_BITS-1:0] update_tag =
      {1'b0, update_pc[20:6]} ^
      {5'b0, update_pc[31:21]};
  //分支和JAL的跳转范围都能由有符号21位偏移精确表示。
  wire [31:0] lookup_target_offset =
      {{11{target_offset[lookup_index][20]}},
       target_offset[lookup_index]};

  //预测命中
  assign lookup_hit =
      valid[lookup_index] && (tag[lookup_index] == lookup_tag);
  //预测跳转结果
  assign lookup_predict_taken =
      lookup_hit && predict_taken[lookup_index];
  //预测跳转目标
  assign lookup_target =
      lookup_predict_taken ? lookup_pc + lookup_target_offset : 32'b0;

  integer i;
  always @(posedge clk or posedge rst) begin
    if (rst) begin
      for (i = 0; i < ENTRIES; i = i + 1)
        valid[i] <= 1'b0;
    end else if (flush) begin
      for (i = 0; i < ENTRIES; i = i + 1)
        valid[i] <= 1'b0;
    end else if (update_valid) begin
      valid[update_index] <= 1'b1;
      tag[update_index] <= update_tag;
      target_offset[update_index] <=
          update_target[20:0] -
          update_pc[20:0];
      predict_taken[update_index] <= update_predict_taken;
    end
  end

endmodule
