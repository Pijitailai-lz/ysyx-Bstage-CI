module ysyx_25110284_RegisterFile #(
    parameter ADDR_WIDTH = 4,
    parameter DATA_WIDTH = 32
)(
    input                   clk,
    input                   wen,
    input [ADDR_WIDTH-1:0]  waddr,  
    input [DATA_WIDTH-1:0]  wdata,
    input [ADDR_WIDTH-1:0]  raddr1, 
    input [ADDR_WIDTH-1:0]  raddr2, 
    output [DATA_WIDTH-1:0] rdata1,
    output [DATA_WIDTH-1:0] rdata2
`ifndef YOSYS
    , output [DATA_WIDTH-1:0] rdata10
`endif
);

`ifndef YOSYS
  (* public *) reg [DATA_WIDTH-1:0] rf [0 : 15];
`else
  reg [DATA_WIDTH-1:0] rf [0 : 15];
`endif

  always @(posedge clk) begin
    if (wen && waddr != 0) begin
      rf[waddr] <= wdata;
    end
  end

  assign rdata1 = (raddr1 == 0) ? {DATA_WIDTH{1'b0}} : rf[raddr1];
  assign rdata2 = (raddr2 == 0) ? {DATA_WIDTH{1'b0}} : rf[raddr2];
`ifndef YOSYS
  assign rdata10 = rf[10]; //a0
`endif
endmodule
