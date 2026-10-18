module bitrev (
  input  sck,
  input  ss,
  input  mosi,
  output miso
);
  reg [7:0] data;
  reg [4:0] bit_count;
  reg miso_bit;

  // SS 高电平时未选中，不能影响其他 SPI 设备。
  assign miso = ss ? 1'b1 : miso_bit;

  // 前 8 个上升沿接收 MOSI，高位先收；SS 拉高时异步复位。
  always @(posedge sck or posedge ss) begin
    if (ss) begin
      data <= 8'b0;
      bit_count <= 5'd0;
    end else begin
      if (bit_count < 5'd8)
        data <= {data[6:0], mosi};
      if (bit_count < 5'd16)
        bit_count <= bit_count + 5'd1;
    end
  end

  // 后 8 位在下降沿准备输出，下一个上升沿由 master 采样。
  // bit_count 为 8～15 时，依次输出 data[0]～data[7]。
  always @(negedge sck or posedge ss) begin
    if (ss)
      miso_bit <= 1'b1;
    else if (bit_count >= 5'd8 && bit_count < 5'd16)
      miso_bit <= data[bit_count[2:0]];
    else
      miso_bit <= 1'b1;
  end
endmodule
