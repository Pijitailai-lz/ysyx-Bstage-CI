`include "NPC_defines.v"

// IF/ID 流水寄存器。up 是上游 IF，down 是下游 ID。
module ysyx_25110284_IFtoID (
  input clk,
  input rst,
  input flush,

  input                        up_valid,
  output                       up_ready,
  input  if_to_id_bundle_t     up_bits,

  output reg                   down_valid,
  input                        down_ready,
  output if_to_id_bundle_t     down_bits
);


  wire up_fire   = up_valid && up_ready;
  wire down_fire = down_valid && down_ready;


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
