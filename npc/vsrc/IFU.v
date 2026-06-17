module IFU (
  input        clk,
  input        rst,
  input  [31:0] next_pc,
`ifdef YOSYS
  input  [31:0] imem_rdata,
  output [7:0]  imem_addr,
`endif
  output [31:0] inst,
  output [31:0] pc,
  output        inst_valid
);
  reg        IFU_state;
  reg [31:0] ifu_raddr;

  assign pc = ifu_raddr;

`ifndef YOSYS
  import "DPI-C" function int pmem_read_dpi(input int raddr);

  reg [31:0] rdata_reg;

  assign inst       = rdata_reg;
  assign inst_valid = IFU_state;

  always @(posedge clk) begin
    rdata_reg <= pmem_read_dpi(ifu_raddr);
  end

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      ifu_raddr <= 32'h80000000;
      IFU_state  <= 1'b0;
    end else begin
      if(IFU_state == 1'b0) begin
        IFU_state <= ~IFU_state;
      end
      else if(IFU_state == 1'b1) begin
        ifu_raddr <= next_pc;
        IFU_state <= ~IFU_state;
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
