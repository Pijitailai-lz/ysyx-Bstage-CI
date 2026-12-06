`include "NPC_defines.v"

`ifdef CONFIG_STATISTICS
`ifndef YOSYS
module ysyx_25110284_StageStats (
  input clk,
  input rst,
  input stage_fire,
  input [2:0] no_send_reason,

  output reg [63:0] no_input_cycles,
  output reg [63:0] redirect_cycles,
  output reg [63:0] exception_cycles,
  output reg [63:0] hazard_cycles,
  output reg [63:0] downstream_stall_cycles,
  output reg [63:0] memory_wait_cycles,
  output reg [63:0] other_cycles
);

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      no_input_cycles         <= 64'b0;
      redirect_cycles         <= 64'b0;
      exception_cycles        <= 64'b0;
      hazard_cycles           <= 64'b0;
      downstream_stall_cycles <= 64'b0;
      memory_wait_cycles      <= 64'b0;
      other_cycles            <= 64'b0;
    end else begin
      if (!stage_fire) begin
        case (no_send_reason)
          `ysyx_25110284_STAGE_REASON_NO_INPUT:
            no_input_cycles <= no_input_cycles + 1'b1;
          `ysyx_25110284_STAGE_REASON_REDIRECT:
            redirect_cycles <= redirect_cycles + 1'b1;
          `ysyx_25110284_STAGE_REASON_EXCEPTION:
            exception_cycles <= exception_cycles + 1'b1;
          `ysyx_25110284_STAGE_REASON_HAZARD:
            hazard_cycles <= hazard_cycles + 1'b1;
          `ysyx_25110284_STAGE_REASON_DOWNSTREAM:
            downstream_stall_cycles <= downstream_stall_cycles + 1'b1;
          `ysyx_25110284_STAGE_REASON_MEMORY:
            memory_wait_cycles <= memory_wait_cycles + 1'b1;
          default:
            other_cycles <= other_cycles + 1'b1;
        endcase
      end
    end
  end

endmodule
`endif
`endif
