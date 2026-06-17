module IFU (
  input        clk,
  input        rst,
  input  [31:0] next_pc,
  input        lsu_stall,
`ifdef YOSYS
  input  [31:0] imem_rdata,
  output [7:0]  imem_addr,
`endif
  output [31:0] inst,
  output [31:0] pc,
  output        inst_valid
);
  reg        ifu_state;
  reg [31:0] ifu_raddr;

  assign pc = ifu_raddr;

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);

  reg [31:0] rdata_reg;

  assign inst       = rdata_reg;
  assign inst_valid = ifu_state;

  always @(posedge clk) begin
    rdata_reg <= pmem_read_dpi(ifu_raddr);
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr <= 32'h80000000;
      ifu_state  <= 1'b0;
    end else begin
      if(ifu_state == 1'b0) begin
        ifu_state <= ~ifu_state;
      end
      else if(ifu_state == 1'b1 && !lsu_stall) begin
        ifu_raddr <= next_pc;
        ifu_state <= ~ifu_state;
      end
    end
  end

`else
  // ========== YOSYS 综合模式 ==========
  assign imem_addr = ifu_raddr[9:2];
  assign inst      = imem_rdata;
  assign inst_valid = 1'b1;

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr <= 32'h80000000;
    end else begin
      ifu_raddr <= next_pc;
    end
  end
`endif

endmodule
