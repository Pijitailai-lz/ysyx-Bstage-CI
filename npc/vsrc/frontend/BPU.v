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

  localparam integer INDEX_BITS = 3;
  localparam integer ENTRIES = 8;
  localparam integer TAG_BITS = 16;

  //BTB表项
  reg        valid [0:ENTRIES-1];
  reg [TAG_BITS-1:0] tag [0:ENTRIES-1];
  reg [31:0] target [0:ENTRIES-1];
  reg        predict_taken [0:ENTRIES-1];

  //预测索引
  wire [INDEX_BITS-1:0] lookup_index = lookup_pc[4:2];
  //预测tag：将未参与索引的27位PC异或折叠成固定16位。
  wire [TAG_BITS-1:0] lookup_tag =
      lookup_pc[20:5] ^
      {5'b0, lookup_pc[31:21]};
  //更新索引
  wire [INDEX_BITS-1:0] update_index = update_pc[4:2];
  //更新tag：使用与查询相同的折叠方式。
  wire [TAG_BITS-1:0] update_tag =
      update_pc[20:5] ^
      {5'b0, update_pc[31:21]};

  //预测命中
  assign lookup_hit =
      valid[lookup_index] && (tag[lookup_index] == lookup_tag);
  //预测跳转结果
  assign lookup_predict_taken =
      lookup_hit && predict_taken[lookup_index];
  //预测跳转目标
  assign lookup_target =
      lookup_predict_taken ? target[lookup_index] : 32'b0;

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
      target[update_index] <= update_target;
      predict_taken[update_index] <= update_predict_taken;
    end
  end

endmodule
