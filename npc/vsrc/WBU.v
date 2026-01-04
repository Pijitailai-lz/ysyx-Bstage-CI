module WBU (
  input        clk,
  input        rst,
  input [4:0]  rd,

  input        is_add,
  input        is_addi,
  input        is_lui,
  input        is_load,
  input        is_jalr,
  input        is_ebreak,
  input [31:0] alu_result,
  input [31:0] load_data,
  input [31:0] current_pc,

  output [31:0] next_pc,
  output [31:0] write_data,
  output        write_en
);

  // 写回数据选择
  assign write_data =
      is_jalr ? (current_pc + 4) :
      is_load ? load_data        :
                alu_result;

  // 写使能
  assign write_en =
    !is_ebreak &&
    (rd != 5'd0) &&
    (is_add || is_addi || is_lui || is_load || is_jalr);


  // PC更新
  assign next_pc =
    is_ebreak ? current_pc :             
    is_jalr   ? (alu_result & 32'hfffffffe) :
                (current_pc + 4);


  always @(posedge clk) begin
    if (!rst && write_en) begin
//      $display("write data : x%0d <= 0x%08x", rd, write_data);
    end
  end

endmodule
