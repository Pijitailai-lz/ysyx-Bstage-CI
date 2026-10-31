module ps2_top_apb(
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

  input         ps2_clk,
  input         ps2_data
);

  localparam FIFO_DEPTH = 16;

  reg [7:0] fifo [0:FIFO_DEPTH-1];
  reg [3:0] read_ptr;
  reg [3:0] write_ptr;
  reg [4:0] fifo_count;

  reg [2:0] ps2_clk_sync;
  reg [2:0] ps2_data_sync;
  reg [3:0] bit_count;
  reg [7:0] shift_data;
  reg       parity_xor;
  reg       apb_read_active;

  wire ps2_clk_fall = ps2_clk_sync[2:1] == 2'b10;
  wire ps2_data_bit = ps2_data_sync[1];

  wire at_data_register = in_paddr[2:0] == 3'd0;
  wire apb_read = in_psel && in_penable && !in_pwrite && at_data_register;
  wire fifo_pop = !apb_read && apb_read_active && (fifo_count != 0);
  wire scan_done = ps2_clk_fall && (bit_count == 4'd10) && ps2_data_bit;
  wire fifo_push = scan_done && (fifo_count < FIFO_DEPTH);

  assign in_pready = in_psel && in_penable;
  assign in_pslverr = 1'b0;
  assign in_prdata = (at_data_register && (fifo_count != 0))
                   ? {24'b0, fifo[read_ptr]}
                   : 32'b0;

  always @(posedge clock) begin
    if (reset) begin
      ps2_clk_sync  <= 3'b111;
      ps2_data_sync <= 3'b111;
      bit_count     <= 4'd0;
      shift_data    <= 8'b0;
      parity_xor    <= 1'b0;
    end else begin
      ps2_clk_sync  <= {ps2_clk_sync[1:0], ps2_clk};
      ps2_data_sync <= {ps2_data_sync[1:0], ps2_data};

      if (ps2_clk_fall) begin
        case (bit_count)
          4'd0: begin
            if (!ps2_data_bit) begin
              shift_data <= 8'b0;
              parity_xor <= 1'b0;
              bit_count  <= 4'd1;
            end
          end
          4'd1, 4'd2, 4'd3, 4'd4,
          4'd5, 4'd6, 4'd7, 4'd8: begin
            shift_data <= {ps2_data_bit, shift_data[7:1]};
            parity_xor <= parity_xor ^ ps2_data_bit;
            bit_count  <= bit_count + 1'b1;
          end
          4'd9: begin
            bit_count <= (parity_xor ^ ps2_data_bit) ? 4'd10 : 4'd0;
          end
          4'd10: begin
            bit_count <= 4'd0;
          end
          default: begin
            bit_count <= 4'd0;
          end
        endcase
      end
    end
  end

  always @(posedge clock) begin
    if (reset) begin
      read_ptr   <= 4'd0;
      write_ptr  <= 4'd0;
      fifo_count <= 5'd0;
      apb_read_active <= 1'b0;
    end else begin
      apb_read_active <= apb_read;

      if (fifo_push) begin
        fifo[write_ptr] <= shift_data;
        write_ptr <= write_ptr + 1'b1;
      end
      if (fifo_pop) begin
        read_ptr <= read_ptr + 1'b1;
      end

      case ({fifo_push, fifo_pop})
        2'b10: fifo_count <= fifo_count + 1'b1;
        2'b01: fifo_count <= fifo_count - 1'b1;
        default: begin
        end
      endcase
    end
  end

endmodule
