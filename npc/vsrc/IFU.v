module IFU (
  input        clk,
  input        rst,
  input  [31:0] next_pc,
`ifdef YOSYS
  input  [31:0] imem_rdata,
  output [7:0]  imem_addr,
`endif
  output [31:0] inst,
  output [31:0] pc
);

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);
`endif

  reg [31:0] pc_reg;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      pc_reg <= 32'h80000000;
    end else begin
      pc_reg <= next_pc;
    end
  end
  assign pc = pc_reg;

`ifdef YOSYS
  assign imem_addr = pc_reg[9:2];
  assign inst = imem_rdata;
`else
  assign inst = pmem_read_dpi(pc_reg);
`endif

endmodule

