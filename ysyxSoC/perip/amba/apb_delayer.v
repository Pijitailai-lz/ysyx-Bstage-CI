module apb_delayer #(
  parameter integer CPU_FREQ_MHZ    = 500,
  parameter integer DEVICE_FREQ_MHZ = 100,
  parameter integer SCALE_SHIFT     = 8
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

  output [31:0] out_paddr,
  output        out_psel,
  output        out_penable,
  output [2:0]  out_pprot,
  output        out_pwrite,
  output [31:0] out_pwdata,
  output [3:0]  out_pstrb,
  input         out_pready,
  input  [31:0] out_prdata,
  input         out_pslverr
);

  localparam [1:0] IDLE    = 2'd0;
  localparam [1:0] SERVICE = 2'd1;
  localparam [1:0] WAIT    = 2'd2;

  localparam integer SCALE =
      (1 << SCALE_SHIFT);
  localparam integer RATIO_Q =
      (CPU_FREQ_MHZ * SCALE + DEVICE_FREQ_MHZ / 2) / DEVICE_FREQ_MHZ;
  localparam integer EXTRA_Q =
      RATIO_Q - SCALE;

  reg [1:0]  state;
  reg [31:0] extra_q;
  reg [31:0] wait_cycles;
  reg [31:0] response_data;
  reg        response_error;

  wire request_active =
      in_psel && in_penable;
  wire device_done =
      request_active && out_pready;

  wire [31:0] extra_q_next =
      extra_q + EXTRA_Q;
  wire [31:0] extra_cycles =
      extra_q_next >> SCALE_SHIFT;
  wire [31:0] wait_cycles_next =
      (extra_cycles == 32'd0) ? 32'd0 : extra_cycles - 32'd1;

  assign out_paddr =
      (state == IDLE || state == SERVICE) ? in_paddr   : 32'b0;
  assign out_psel =
      (state == IDLE || state == SERVICE) ? in_psel    : 1'b0;
  assign out_penable =
      (state == IDLE || state == SERVICE) ? in_penable : 1'b0;
  assign out_pprot =
      (state == IDLE || state == SERVICE) ? in_pprot   : 3'b0;
  assign out_pwrite =
      (state == IDLE || state == SERVICE) ? in_pwrite  : 1'b0;
  assign out_pwdata =
      (state == IDLE || state == SERVICE) ? in_pwdata  : 32'b0;
  assign out_pstrb =
      (state == IDLE || state == SERVICE) ? in_pstrb   : 4'b0;

  assign in_pready   = (state == WAIT) && (wait_cycles == 32'd0);
  assign in_prdata   = response_data;
  assign in_pslverr  = response_error;

  always @(posedge clock) begin
    if (reset) begin
      state          <= IDLE;
      extra_q        <= 32'd0;
      wait_cycles    <= 32'd0;
      response_data  <= 32'd0;
      response_error <= 1'b0;
    end else begin
      case (state)
        IDLE: begin
          if (in_psel && !in_penable) begin
            extra_q <= EXTRA_Q;
            state   <= SERVICE;
          end
        end

        SERVICE: begin
          if (device_done) begin
            response_data  <= out_prdata;
            response_error <= out_pslverr;
            wait_cycles    <= wait_cycles_next;
            state          <= WAIT;
          end else begin
            extra_q <= extra_q_next;
          end
        end

        WAIT: begin
          if (wait_cycles == 32'd0)
            state <= IDLE;
          else
            wait_cycles <= wait_cycles - 32'd1;
        end

        default: begin
          state <= IDLE;
        end
      endcase
    end
  end

endmodule
