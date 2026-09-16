module ysyx_25110284_RegisterFile #(
    parameter ADDR_WIDTH = 5,
    parameter DATA_WIDTH = 32
)(
    input                   clk,
    input                   wen,
    input [ADDR_WIDTH-1:0]  waddr,  
    input [DATA_WIDTH-1:0]  wdata,
    input [ADDR_WIDTH-1:0]  raddr1, 
    input [ADDR_WIDTH-1:0]  raddr2, 
    output [DATA_WIDTH-1:0] rdata1,
    output [DATA_WIDTH-1:0] rdata2,
    output [DATA_WIDTH-1:0] rdata10
);

  (* public *) reg [DATA_WIDTH-1:0] rf [0 : 31];

  always @(posedge clk) begin
    if (wen && waddr != 0) begin
      rf[waddr] <= wdata;
    end
  end

  assign rdata1 = rf[raddr1];
  assign rdata2 = rf[raddr2];
  assign rdata10 = rf[10]; //a0
endmodule
