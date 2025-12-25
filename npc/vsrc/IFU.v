module IFU (
  input        clk,        
  input        rst,       
  input  [31:0] next_pc,

  output [31:0] pc   
);

  reg [31:0] pc_reg;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_reg <= 32'h80000000;
    end else begin
      pc_reg <= next_pc;
    end
  end
  
  assign pc = pc_reg;

endmodule