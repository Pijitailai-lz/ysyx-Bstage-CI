//IFU(Instruction Fetch Unit): 负责根据当前PC从存储器中取出一条指令
module IFU (
  input        clk,        
  input        rst,       
  input  [31:0] next_pc,
  output [31:0] inst,
  output [31:0] pc   
);

  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void itrace(input int pc, input int inst);

  reg [31:0] pc_reg;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_reg <= 32'h80000000;
    end else begin
      pc_reg <= next_pc;
    end
  end
  
  assign pc = pc_reg;

  assign inst = pmem_read_dpi(pc_reg);
  always @(posedge clk) begin
    if (!rst) itrace(pc_reg, inst);
  end
endmodule
