module ysyx_25110284_RegisterFile #(
  parameter ADDR_WIDTH = 4,
  parameter DATA_WIDTH = 32
)(
  //写口
  input                   clk,
  input                   wen,
  input [ADDR_WIDTH-1:0]  waddr,
  input [DATA_WIDTH-1:0]  wdata,

  //读口
  input [ADDR_WIDTH-1:0]  raddr1,
  input [ADDR_WIDTH-1:0]  raddr2,
  output [DATA_WIDTH-1:0] rdata1,
  output [DATA_WIDTH-1:0] rdata2
`ifndef YOSYS
  , output [DATA_WIDTH-1:0] rdata10
`endif
);

  //寄存器堆
  reg [DATA_WIDTH-1:0] rf [0 : 15];

  //写回
  always @(posedge clk) begin
    if (wen && waddr != 0) begin
      rf[waddr] <= wdata;
    end
  end

  //组合读
  assign rdata1 = (raddr1 == 0) ? {DATA_WIDTH{1'b0}} : rf[raddr1];
  assign rdata2 = (raddr2 == 0) ? {DATA_WIDTH{1'b0}} : rf[raddr2];
`ifndef YOSYS
  //a0 观察值
  assign rdata10 = rf[10];
`endif
endmodule
