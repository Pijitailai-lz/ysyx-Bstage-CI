module psram(
  input sck,
  input ce_n,
  inout [3:0] dio
);

  localparam [7:0] CMD_QUAD_READ  = 8'heb;
  localparam [7:0] CMD_QUAD_WRITE = 8'h38;
  localparam [7:0] CMD_ENTER_QPI  = 8'h35;
  localparam [7:0] CMD_EXIT_QPI   = 8'hf5;

  reg [7:0] mem [0:4 * 1024 * 1024 -1];

  reg        qpi_mode;
  reg        transaction_qpi;
  reg [6:0]  command_prefix;
  reg [3:0]  qpi_command_high;
  reg [7:0]  operation;
  reg [23:0] address;
  reg [3:0]  previous_write_nibble;
  reg [4:0]  counter;

  initial begin
    qpi_mode = 1'b0;
    transaction_qpi = 1'b0;
    command_prefix = 7'b0;
    qpi_command_high = 4'b0;
    operation = 8'b0;
    address = 24'b0;
    previous_write_nibble = 4'b0;
    counter = 5'b0;
  end

  wire [3:0] din = dio;

  reg [1:0]  byte_offset;
  reg [21:0] read_byte_address;
  reg [7:0]  read_byte;
  reg [3:0]  read_nibble;
  reg        read_drive;

  always @(*) begin
    byte_offset = 2'b0;

    if (transaction_qpi) begin
      case (counter)
        5'd14: byte_offset = 2'd0;
        5'd15: byte_offset = 2'd0;
        5'd16: byte_offset = 2'd1;
        5'd17: byte_offset = 2'd1;
        5'd18: byte_offset = 2'd2;
        5'd19: byte_offset = 2'd2;
        5'd20: byte_offset = 2'd3;
        5'd21: byte_offset = 2'd3;
        default: byte_offset = 2'd0;
      endcase
    end else begin
      case (counter)
        5'd20: byte_offset = 2'd0;
        5'd21: byte_offset = 2'd0;
        5'd22: byte_offset = 2'd1;
        5'd23: byte_offset = 2'd1;
        5'd24: byte_offset = 2'd2;
        5'd25: byte_offset = 2'd2;
        5'd26: byte_offset = 2'd3;
        5'd27: byte_offset = 2'd3;
        default: byte_offset = 2'd0;
      endcase
    end

    read_byte_address = address[21:0] + {20'b0, byte_offset};
    read_byte = mem[read_byte_address];
    read_nibble = counter[0] ? read_byte[3:0] : read_byte[7:4];

    read_drive =
        !ce_n &&
        (operation == CMD_QUAD_READ) &&
        ((transaction_qpi && (counter >= 5'd14) && (counter <= 5'd21)) ||
         (!transaction_qpi && (counter >= 5'd20) && (counter <= 5'd27)));
  end

  assign dio = read_drive ? read_nibble : 4'bz;

  always @(posedge sck or posedge ce_n) begin
    if (ce_n) begin
      transaction_qpi      <= qpi_mode;
      command_prefix       <= 7'b0;
      qpi_command_high     <= 4'b0;
      operation            <= 8'b0;
      address              <= 24'b0;
      previous_write_nibble <= 4'b0;
    end else if (!transaction_qpi) begin
      if (counter < 5'd8) begin
        command_prefix <= {command_prefix[5:0], din[0]};
        if (counter == 5'd7) begin
          operation <= {command_prefix, din[0]};
          if ({command_prefix, din[0]} == CMD_ENTER_QPI) begin
            qpi_mode <= 1'b1;
          end else if ({command_prefix, din[0]} != CMD_QUAD_READ &&
                       {command_prefix, din[0]} != CMD_QUAD_WRITE) begin
            $fatal(1, "psram: unsupported command %02x", {command_prefix, din[0]});
          end
        end
      end else if (counter < 5'd14) begin
        address <= {address[19:0], din};
        if (counter == 5'd13 && address[23:22] != 2'b0)
          $fatal(1, "psram: address 0x%06x exceeds the 4 MiB device", {address[19:0], din});
      end else if (operation == CMD_QUAD_WRITE) begin
        case (counter)
          5'd15: mem[address[21:0]]         <= {previous_write_nibble, din};
          5'd17: mem[address[21:0] + 22'd1] <= {previous_write_nibble, din};
          5'd19: mem[address[21:0] + 22'd2] <= {previous_write_nibble, din};
          5'd21: mem[address[21:0] + 22'd3] <= {previous_write_nibble, din};
          default: ;
        endcase
        previous_write_nibble <= din;
      end
    end else begin
      if (counter < 5'd2) begin
        if (counter == 5'd0)
          qpi_command_high <= din;
        else begin
          operation <= {qpi_command_high, din};
          if ({qpi_command_high, din} == CMD_EXIT_QPI)
            qpi_mode <= 1'b0;
          else if ({qpi_command_high, din} != CMD_QUAD_READ &&
                   {qpi_command_high, din} != CMD_QUAD_WRITE)
            $fatal(1, "psram: unsupported QPI command %02x",
                   {qpi_command_high, din});
        end
      end else if (counter < 5'd8) begin
        address <= {address[19:0], din};
        if (counter == 5'd7 && address[23:22] != 2'b0)
          $fatal(1, "psram: address 0x%06x exceeds the 4 MiB device",
                 {address[19:0], din});
      end else if (operation == CMD_QUAD_WRITE) begin
        case (counter)
          5'd9:  mem[address[21:0]]         <= {previous_write_nibble, din};
          5'd11: mem[address[21:0] + 22'd1] <= {previous_write_nibble, din};
          5'd13: mem[address[21:0] + 22'd2] <= {previous_write_nibble, din};
          5'd15: mem[address[21:0] + 22'd3] <= {previous_write_nibble, din};
          default: ;
        endcase
        previous_write_nibble <= din;
      end
    end
  end

  always @(negedge sck or posedge ce_n) begin
    if (ce_n)
      counter <= 5'b0;
    else
      counter <= counter + 5'b1;
  end

endmodule
