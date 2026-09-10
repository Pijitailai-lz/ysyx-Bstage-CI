`include "NPC_defines.v"

// AXI4 memory slave. Only single-beat transactions are implemented.
// Simulation uses DPI pmem. Synthesis/Yosys uses a small on-chip memory array.
module ysyx_25110284_Memory #(parameter ADDR_WIDTH = 8, DATA_WIDTH = 32) (
  input  clk, input  rst,
  input  axi_m2s_bundle_t axi_m2s,
  output axi_s2m_bundle_t axi_s2m
);

`ifdef  YOSYS
  reg [DATA_WIDTH-1:0] mem [0:(1<<ADDR_WIDTH)-1];
`else
  import "DPI-C" function int  pmem_read_dpi (input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);
`endif

  reg [DATA_WIDTH-1:0] rdata_r;
  reg        rvalid_r;
  reg        bvalid_r;
  reg [31:0] awaddr_r;
  reg [DATA_WIDTH-1:0] wdata_r;
  reg [DATA_WIDTH/8-1:0] wstrb_r;
  reg        aw_pending;
  reg        w_pending;
  integer i;

  always @(*) begin
    axi_s2m = '0;
    axi_s2m.arready = !rvalid_r;
    axi_s2m.rvalid  = rvalid_r;
    axi_s2m.rdata   = rdata_r;
    axi_s2m.rlast   = 1'b1;
    axi_s2m.awready = !aw_pending & !bvalid_r;
    axi_s2m.wready  = !w_pending & !bvalid_r;
    axi_s2m.bvalid  = bvalid_r;
  end

  wire aw_fire = axi_m2s.awvalid & axi_s2m.awready;
  wire w_fire  = axi_m2s.wvalid  & axi_s2m.wready;
  wire write_ready = (aw_pending | aw_fire) & (w_pending | w_fire) & !bvalid_r;
  wire [ADDR_WIDTH-1:0] raddr = axi_m2s.araddr[ADDR_WIDTH+1:2];
  wire [31:0] write_addr = aw_fire ? axi_m2s.awaddr : awaddr_r;
  wire [DATA_WIDTH-1:0] write_data = w_fire ? axi_m2s.wdata : wdata_r;
  wire [DATA_WIDTH/8-1:0] write_strb = w_fire ? axi_m2s.wstrb : wstrb_r;
  wire [ADDR_WIDTH-1:0] waddr = write_addr[ADDR_WIDTH+1:2];

  always @(posedge clk or posedge rst) begin
    if (rst) begin
      rvalid_r <= 1'b0; 
      rdata_r <= 32'b0; 
      bvalid_r <= 1'b0;
      awaddr_r <= 32'b0;
      wdata_r <= 32'b0;
      wstrb_r <= 4'b0;
      aw_pending <= 1'b0;
      w_pending <= 1'b0;
    end else begin
      if (axi_m2s.arvalid & axi_s2m.arready) begin
`ifdef  YOSYS
        rdata_r  <= mem[raddr];
`else
        rdata_r  <= pmem_read_dpi(axi_m2s.araddr);
`endif
        rvalid_r <= 1'b1;
      end else if (rvalid_r & axi_m2s.rready) begin
        rvalid_r <= 1'b0;
      end

      if (aw_fire) begin
        awaddr_r <= axi_m2s.awaddr;
        aw_pending <= 1'b1;
      end
      if (w_fire) begin
        wdata_r <= axi_m2s.wdata;
        wstrb_r <= axi_m2s.wstrb;
        w_pending <= 1'b1;
      end
      if (write_ready) begin
`ifdef  YOSYS
        for (i = 0; i < DATA_WIDTH/8; i = i + 1) begin
          if (write_strb[i]) mem[waddr][i*8+:8] <= write_data[i*8+:8];
        end
`else
        pmem_write_dpi(write_addr, write_data, {4'b0, write_strb});
`endif
        bvalid_r <= 1'b1;
        aw_pending <= 1'b0;
        w_pending <= 1'b0;
      end else if (bvalid_r & axi_m2s.bready) begin
        bvalid_r <= 1'b0;
      end
    end
  end

endmodule
