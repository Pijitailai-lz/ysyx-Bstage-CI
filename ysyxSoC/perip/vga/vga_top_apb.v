module vga_top_apb(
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

  output [7:0]  vga_r,
  output [7:0]  vga_g,
  output [7:0]  vga_b,
  output        vga_hsync,
  output        vga_vsync,
  output        vga_valid
);

  localparam H_FRONT_PORCH = 96;
  localparam H_ACTIVE      = 144;
  localparam H_BACK_PORCH  = 784;
  localparam H_TOTAL       = 800;
  localparam V_FRONT_PORCH = 2;
  localparam V_ACTIVE      = 35;
  localparam V_BACK_PORCH  = 515;
  localparam V_TOTAL       = 525;

  localparam SCREEN_W = 640;
  localparam SCREEN_H = 480;
  localparam FB_BYTES = SCREEN_W * SCREEN_H * 4;

  reg [7:0] framebuffer [0:FB_BYTES-1];

  reg [9:0] h_count;
  reg [9:0] v_count;

  wire access = in_psel && in_penable;
  wire [20:0] framebuffer_addr = in_paddr[20:0];
  wire framebuffer_in_range = framebuffer_addr <= (FB_BYTES - 4);
  wire framebuffer_write = access && in_pwrite && framebuffer_in_range;
  wire [9:0] pixel_x = h_count - (H_ACTIVE + 1);
  wire [9:0] pixel_y = v_count - (V_ACTIVE + 1);
  wire [18:0] pixel_index = vga_valid
                          ? ({9'b0, pixel_y} * 19'd640 + {9'b0, pixel_x})
                          : 19'b0;
  wire [20:0] pixel_addr = {pixel_index, 2'b00};

  assign in_pready = access;
  assign in_pslverr = access && !framebuffer_in_range;
  assign in_prdata = framebuffer_in_range
                   ? {framebuffer[framebuffer_addr + 3],
                      framebuffer[framebuffer_addr + 2],
                      framebuffer[framebuffer_addr + 1],
                      framebuffer[framebuffer_addr]}
                   : 32'b0;

  assign vga_hsync = h_count > H_FRONT_PORCH;
  assign vga_vsync = v_count > V_FRONT_PORCH;
  assign vga_valid = (h_count > H_ACTIVE) &&
                     (h_count <= H_BACK_PORCH) &&
                     (v_count > V_ACTIVE) &&
                     (v_count <= V_BACK_PORCH);

  assign vga_r = vga_valid ? framebuffer[pixel_addr + 2] : 8'b0;
  assign vga_g = vga_valid ? framebuffer[pixel_addr + 1] : 8'b0;
  assign vga_b = vga_valid ? framebuffer[pixel_addr]     : 8'b0;

  always @(posedge clock) begin
    if (reset) begin
      h_count <= 10'd1;
      v_count <= 10'd1;
    end else begin
      if (h_count == H_TOTAL) begin
        h_count <= 10'd1;
        if (v_count == V_TOTAL) begin
          v_count <= 10'd1;
        end else begin
          v_count <= v_count + 1'b1;
        end
      end else begin
        h_count <= h_count + 1'b1;
      end
    end
  end

  always @(posedge clock) begin
    if (framebuffer_write) begin
      if (in_pstrb[0]) framebuffer[framebuffer_addr]     <= in_pwdata[7:0];
      if (in_pstrb[1]) framebuffer[framebuffer_addr + 1] <= in_pwdata[15:8];
      if (in_pstrb[2]) framebuffer[framebuffer_addr + 2] <= in_pwdata[23:16];
      if (in_pstrb[3]) framebuffer[framebuffer_addr + 3] <= in_pwdata[31:24];
    end
  end

  integer i;
  initial begin
    for (i = 0; i < FB_BYTES; i = i + 1)
      framebuffer[i] = 8'b0;
  end

endmodule
