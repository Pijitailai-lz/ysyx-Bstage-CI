module RegisterFile #(
    parameter ADDR_WIDTH = 5,   // 5 bits → 32 registers
    parameter DATA_WIDTH = 32
)(
    input                   clk,
    input                   wen,
    input [ADDR_WIDTH-1:0]  waddr,  // [4:0]
    input [DATA_WIDTH-1:0]  wdata,
    input [ADDR_WIDTH-1:0]  raddr1, // [4:0]
    input [ADDR_WIDTH-1:0]  raddr2, // [4:0]
    output [DATA_WIDTH-1:0] rdata1,
    output [DATA_WIDTH-1:0] rdata2
);

  (* public *) reg [DATA_WIDTH-1:0] rf [0 : 31];

  // 👇 关键：初始化所有寄存器为 0（仿真用）
  initial begin
      for (integer i = 0; i < 32; i = i + 1) begin
          rf[i] = 0;
      end
  end

  // 同步写入（x0 的写入由顶层控制，通常被屏蔽）
  always @(posedge clk) begin
    if (wen) begin
      rf[waddr] <= wdata;
    end
  end

  assign rdata1 = rf[raddr1];
  assign rdata2 = rf[raddr2];

endmodule