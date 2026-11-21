`include "NPC_defines.v"

// MEM/WB 流水寄存器。up 是上游 MEM，down 是下游 WB。
module ysyx_25110284_MEMtoWB (
  input clk,
  input rst,
  input flush,

  input                        up_valid,
  output                       up_ready,
  input  mem_to_wb_bundle_t    up_bits,

  output reg                   down_valid,
  input                        down_ready,
  output mem_to_wb_bundle_t    down_bits
);

  // 上下游各自只有 valid 和 ready 同时有效时，才算一次真正传输。
  wire up_fire   = up_valid && up_ready;
  wire down_fire = down_valid && down_ready;

  // 寄存器为空时可以直接装入；
  // 寄存器已满时，只有 down_fire 表示本拍会腾出位置，才能装入新数据。
  assign up_ready = !down_valid || down_fire;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      down_valid <= 1'b0;
      down_bits  <= '0;
    end else if (flush) begin
      down_valid <= 1'b0;
    end else if (up_ready) begin
      down_valid <= up_valid;
      if (up_fire)
        down_bits <= up_bits;
    end
  end

endmodule
