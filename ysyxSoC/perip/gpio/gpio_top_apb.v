module gpio_top_apb(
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

  output [15:0] gpio_out,
  input  [15:0] gpio_in,
  output [7:0]  gpio_seg_0,
  output [7:0]  gpio_seg_1,
  output [7:0]  gpio_seg_2,
  output [7:0]  gpio_seg_3,
  output [7:0]  gpio_seg_4,
  output [7:0]  gpio_seg_5,
  output [7:0]  gpio_seg_6,
  output [7:0]  gpio_seg_7
);

  localparam [3:0] REG_LED = 4'h0;
  localparam [3:0] REG_SW  = 4'h4;
  localparam [3:0] REG_SEG = 4'h8;

  reg  [15:0] led_data;
  reg  [31:0] seg_data;
  reg  [31:0] prdata;

  wire        access    = in_psel && in_penable;
  wire [3:0]  reg_addr  = in_paddr[3:0];
  wire        valid_reg = (reg_addr == REG_LED) ||
                          (reg_addr == REG_SW)  ||
                          (reg_addr == REG_SEG);
  wire [15:0] led_write_mask = {
    {8{in_pstrb[1]}},
    {8{in_pstrb[0]}}
  };
  wire [31:0] word_write_mask = {
    {8{in_pstrb[3]}},
    {8{in_pstrb[2]}},
    {8{in_pstrb[1]}},
    {8{in_pstrb[0]}}
  };

  function [7:0] seg_decode;
    input [3:0] value;
    begin
      case (value)
        4'd0: seg_decode = 8'b11111100;
        4'd1: seg_decode = 8'b01100000;
        4'd2: seg_decode = 8'b11011010;
        4'd3: seg_decode = 8'b11110010;
        4'd4: seg_decode = 8'b01100110;
        4'd5: seg_decode = 8'b10110110;
        4'd6: seg_decode = 8'b10111110;
        4'd7: seg_decode = 8'b11100000;
        4'd8: seg_decode = 8'b11111110;
        4'd9: seg_decode = 8'b11110110;
        4'd10: seg_decode = 8'b11101110;
        4'd11: seg_decode = 8'b00111110;
        4'd12: seg_decode = 8'b10011100;
        4'd13: seg_decode = 8'b01111010;
        4'd14: seg_decode = 8'b10011110;
        4'd15: seg_decode = 8'b10001110;
        default: seg_decode = 8'b00000000;
      endcase
    end
  endfunction

  assign in_pready = access;
  assign in_pslverr = access && !valid_reg;
  assign in_prdata = prdata;
  assign gpio_out = led_data;

  assign gpio_seg_0 = ~seg_decode(seg_data[3:0]);
  assign gpio_seg_1 = ~seg_decode(seg_data[7:4]);
  assign gpio_seg_2 = ~seg_decode(seg_data[11:8]);
  assign gpio_seg_3 = ~seg_decode(seg_data[15:12]);
  assign gpio_seg_4 = ~seg_decode(seg_data[19:16]);
  assign gpio_seg_5 = ~seg_decode(seg_data[23:20]);
  assign gpio_seg_6 = ~seg_decode(seg_data[27:24]);
  assign gpio_seg_7 = ~seg_decode(seg_data[31:28]);

  always @(*) begin
    case (reg_addr)
      REG_LED: prdata = {16'b0, led_data};
      REG_SW:  prdata = {16'b0, gpio_in};
      REG_SEG: prdata = seg_data;
      default: prdata = 32'b0;
    endcase
  end

  always @(posedge clock) begin
    if (reset) begin
      led_data <= 16'b0;
      seg_data <= 32'b0;
    end else if (access && in_pwrite) begin
      case (reg_addr)
        REG_LED: begin
          led_data <= (led_data & ~led_write_mask) |
                      (in_pwdata[15:0] & led_write_mask);
        end
        REG_SEG: begin
          seg_data <= (seg_data & ~word_write_mask) |
                      (in_pwdata & word_write_mask);
        end
        default: begin
        end
      endcase
    end
  end

endmodule
