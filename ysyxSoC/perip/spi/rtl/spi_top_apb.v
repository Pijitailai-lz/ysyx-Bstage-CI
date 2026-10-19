// define this macro to enable fast behavior simulation
// for flash by skipping SPI transfers
`define FAST_FLASH

module spi_top_apb #(
  parameter flash_addr_start = 32'h30000000,
  parameter flash_addr_end   = 32'h3fffffff,
  parameter spi_ss_num       = 8
) (
  input         clock,
  input         reset,
  input  [31:0] in_paddr,
  input         in_psel,
  input         in_penable,
  input  [2:0]  in_pprot,
  input         in_pwrite,
  input  [31:0] in_pwdata,
  input  [3:0]  in_pstrb,
  output        in_pready,
  output [31:0] in_prdata,
  output        in_pslverr,

  output                  spi_sck,
  output [spi_ss_num-1:0] spi_ss,
  output                  spi_mosi,
  input                   spi_miso,
  output                  spi_irq_out
);

`ifdef FAST_FLASH

wire [31:0] data;
parameter invalid_cmd = 8'h0;
flash_cmd flash_cmd_i(
  .clock(clock),
  .valid(in_psel && !in_penable),
  .cmd(in_pwrite ? invalid_cmd : 8'h03),
  .addr({8'b0, in_paddr[23:2], 2'b0}),
  .data(data)
);
assign spi_sck    = 1'b0;
assign spi_ss     = 8'b0;
assign spi_mosi   = 1'b1;
assign spi_irq_out= 1'b0;
assign in_pslverr = 1'b0;
assign in_pready  = in_penable && in_psel && !in_pwrite;
assign in_prdata  = data[31:0];

`else

  localparam XIP_IDLE      = 4'd0;
  localparam XIP_TX1       = 4'd1;
  localparam XIP_TX0       = 4'd2;
  localparam XIP_DIV       = 4'd3;
  localparam XIP_CTRL_CFG  = 4'd4;
  localparam XIP_SS        = 4'd5;
  localparam XIP_CTRL_GO   = 4'd6;
  localparam XIP_WAIT_IRQ  = 4'd7;
  localparam XIP_RX        = 4'd8;
  localparam XIP_DONE      = 4'd9;

  wire spi_reg_sel = in_paddr >= 32'h1000_1000 &&
                     in_paddr <  32'h1000_2000;
  wire flash_sel   = in_paddr >= flash_addr_start &&
                     in_paddr <= flash_addr_end;
  wire flash_write = flash_sel && in_pwrite;
  wire xip_setup   = flash_sel && !in_pwrite && in_psel && !in_penable;

  reg [3:0]  xip_state;
  reg [23:0] xip_addr;
  reg [31:0] xip_rdata;

  reg [4:0]  spi_wb_adr;
  reg [31:0] spi_wb_dat_i;
  reg [3:0]  spi_wb_sel;
  reg        spi_wb_we;
  reg        spi_wb_stb;
  reg        spi_wb_cyc;
  wire [31:0] spi_wb_dat_o;
  wire        spi_wb_ack;
  wire        spi_wb_err;
  wire        spi_wb_irq;

  always @(*) begin
    spi_wb_adr   = 5'h00;
    spi_wb_dat_i = 32'h0;
    spi_wb_sel   = 4'hf;
    spi_wb_we    = 1'b0;
    spi_wb_stb   = 1'b0;
    spi_wb_cyc   = 1'b0;

    // 等待中断期间不能访问寄存器：任何 ack 都会清掉 wb_int_o。
    if (xip_state != XIP_IDLE && xip_state != XIP_DONE &&
        xip_state != XIP_WAIT_IRQ) begin
      spi_wb_stb = 1'b1;
      spi_wb_cyc = 1'b1;
    end

    case (xip_state)
      XIP_TX1: begin
        spi_wb_adr   = 5'h04;
        spi_wb_dat_i = 32'h0300_0000 | {8'h00, xip_addr};
        spi_wb_we    = 1'b1;
      end
      XIP_TX0: begin
        spi_wb_adr   = 5'h00;
        spi_wb_dat_i = 32'h0000_0000;
        spi_wb_we    = 1'b1;
      end
      XIP_DIV: begin
        spi_wb_adr   = 5'h14;
        spi_wb_dat_i = 32'h0000_0000;
        spi_wb_we    = 1'b1;
      end
      XIP_CTRL_CFG: begin
        spi_wb_adr   = 5'h10;
        // IE | ASS | TX_NEG | CHAR_LEN=64
        spi_wb_dat_i = 32'h0000_3440;
        spi_wb_we    = 1'b1;
      end
      XIP_SS: begin
        spi_wb_adr   = 5'h18;
        spi_wb_dat_i = 32'h0000_0001;
        spi_wb_we    = 1'b1;
      end
      XIP_CTRL_GO: begin
        spi_wb_adr   = 5'h10;
        spi_wb_dat_i = 32'h0000_3540;
        spi_wb_we    = 1'b1;
      end
      XIP_RX: begin
        spi_wb_adr = 5'h00;
      end
      default: begin
      end
    endcase
  end

  always @(posedge clock or posedge reset) begin
    if (reset) begin
      xip_state <= XIP_IDLE;
      xip_addr  <= 24'h0;
      xip_rdata <= 32'h0;
    end else begin
      case (xip_state)
        XIP_IDLE: begin
          if (xip_setup) begin
            xip_addr  <= in_paddr[23:0] - flash_addr_start[23:0];
            xip_state <= XIP_TX1;
          end
        end
        XIP_TX1:      if (spi_wb_ack) xip_state <= XIP_TX0;
        XIP_TX0:      if (spi_wb_ack) xip_state <= XIP_DIV;
        XIP_DIV:      if (spi_wb_ack) xip_state <= XIP_CTRL_CFG;
        XIP_CTRL_CFG: if (spi_wb_ack) xip_state <= XIP_SS;
        XIP_SS:       if (spi_wb_ack) xip_state <= XIP_CTRL_GO;
        XIP_CTRL_GO:  if (spi_wb_ack) xip_state <= XIP_WAIT_IRQ;
        // ctrl[IE] 置位时，SPI master 在传输结束拉高 wb_int_o。
        XIP_WAIT_IRQ: if (normal_wb_irq) xip_state <= XIP_RX;
        XIP_RX: begin
          if (spi_wb_ack) begin
            xip_rdata <= {spi_wb_dat_o[7:0],
                          spi_wb_dat_o[15:8],
                          spi_wb_dat_o[23:16],
                          spi_wb_dat_o[31:24]};
            xip_state <= XIP_DONE;
          end
        end
        XIP_DONE: begin
          if (in_psel && in_penable)
            xip_state <= XIP_IDLE;
        end
        default: xip_state <= XIP_IDLE;
      endcase
    end
  end

  wire normal_wb_cyc = in_penable && in_psel && spi_reg_sel;
  wire normal_wb_stb = in_psel && spi_reg_sel;
  wire normal_wb_ack;
  wire normal_wb_err;
  wire normal_wb_irq;
  wire [31:0] normal_wb_dat_o;

spi_top u0_spi_top (
  .wb_clk_i(clock),
  .wb_rst_i(reset),
  .wb_adr_i(normal_wb_cyc || normal_wb_stb ? in_paddr[4:0] : spi_wb_adr),
  .wb_dat_i(normal_wb_cyc || normal_wb_stb ? in_pwdata : spi_wb_dat_i),
  .wb_dat_o(normal_wb_dat_o),
  .wb_sel_i(normal_wb_cyc || normal_wb_stb ? in_pstrb : spi_wb_sel),
  .wb_we_i (normal_wb_cyc || normal_wb_stb ? in_pwrite : spi_wb_we),
  .wb_stb_i(normal_wb_cyc || normal_wb_stb ? normal_wb_stb : spi_wb_stb),
  .wb_cyc_i(normal_wb_cyc ? normal_wb_cyc : spi_wb_cyc),
  .wb_ack_o(normal_wb_ack),
  .wb_err_o(normal_wb_err),
  .wb_int_o(normal_wb_irq),

  .ss_pad_o(spi_ss),
  .sclk_pad_o(spi_sck),
  .mosi_pad_o(spi_mosi),
  .miso_pad_i(spi_miso)
);

  assign spi_wb_ack = normal_wb_ack;
  assign spi_wb_dat_o = normal_wb_dat_o;
  assign spi_wb_err = normal_wb_err;
  assign spi_wb_irq = normal_wb_irq;

  assign in_prdata  = spi_reg_sel ? normal_wb_dat_o : xip_rdata;
  assign in_pready  = spi_reg_sel ? normal_wb_ack :
                       (flash_write && in_psel && in_penable) ||
                       (xip_state == XIP_DONE && in_psel && in_penable);
  assign in_pslverr = spi_reg_sel ? normal_wb_err : flash_write;
  assign spi_irq_out = normal_wb_irq;

`endif // FAST_FLASH

endmodule
