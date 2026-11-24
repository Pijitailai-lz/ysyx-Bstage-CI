`include "NPC_defines.v"

module ysyx_25110284_EXtoMEM (
  input clk,
  input rst,
  input flush,

  input                        up_valid,
  output                       up_ready,
  input  ex_to_mem_bundle_t    up_bits,

  output reg                   down_valid,
  input                        down_ready,
  output ex_to_mem_bundle_t    down_bits
);

  assign up_ready  = !down_valid || (down_valid && down_ready);

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      down_valid <= 1'b0;
      down_bits  <= '0;
    end else if (flush) begin
      down_valid <= 1'b0;
    end else if (up_ready) begin
      down_valid <= up_valid;
      if (up_valid)
        down_bits <= up_bits;
    end
  end

endmodule
