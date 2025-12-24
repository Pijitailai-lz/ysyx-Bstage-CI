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

  // 初始化所有寄存器为 0（仿真用）
  initial begin
      for (integer i = 0; i < 32; i = i + 1) begin
          rf[i] = 0;
      end
  end

  // 同步写入：禁止写入 x0（地址 0）
  always @(posedge clk) begin
    if (wen && waddr != 0) begin
      rf[waddr] <= wdata;
    end
  end

  // 显示前16个寄存器值（可选：调试用）
  always @(posedge clk) begin
    $display("Cycle: Register values");
    $display("x0:  0x%08x  x1:  0x%08x  x2:  0x%08x  x3:  0x%08x", 
             rf[0], rf[1], rf[2], rf[3]);
    $display("x4:  0x%08x  x5:  0x%08x  x6:  0x%08x  x7:  0x%08x", 
             rf[4], rf[5], rf[6], rf[7]);
    $display("x8:  0x%08x  x9:  0x%08x  x10: 0x%08x  x11: 0x%08x", 
             rf[8], rf[9], rf[10], rf[11]);
    $display("x12: 0x%08x  x13: 0x%08x  x14: 0x%08x  x15: 0x%08x", 
             rf[12], rf[13], rf[14], rf[15]);
    $display("----------------------------------------");
  end

  // 读端口：直接输出（x0 读出来永远是 0，因为 rf[0] 不会被改写）
  assign rdata1 = rf[raddr1];
  assign rdata2 = rf[raddr2];

endmodule