module LSU (
  input        is_load,
  input        is_store,
  input        is_lbu,
  input        is_lw,
  input        mem_byte,
  input [31:0] alu_result,
  input [31:0] rs2_data,
  input [31:0] mem_rdata,

  output [31:0] mem_addr,
  output        mem_wen,
  output        mem_ren,
  output reg [31:0] mem_wdata,
  output reg [3:0]  wmask,
  output reg [31:0] load_data
);

  // 地址直通
  assign mem_addr = alu_result & 32'hffff_fffc;

  // 读写使能
  assign mem_wen = is_store;
  assign mem_ren = is_load;

  // ===============================
  // Store：生成 wmask 和 mem_wdata
  // ===============================
  always @(*) begin
    mem_wdata = 32'b0;
    wmask     = 4'b0000;

    if (is_store) begin
      if (mem_byte) begin
        // sb
        case (mem_addr[1:0])
          2'b00: begin wmask = 4'b0001; mem_wdata = rs2_data << 0;  end
          2'b01: begin wmask = 4'b0010; mem_wdata = rs2_data << 8;  end
          2'b10: begin wmask = 4'b0100; mem_wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; mem_wdata = rs2_data << 24; end
        endcase
      end else begin
        // sw
        wmask     = 4'b1111;
        mem_wdata = rs2_data;
      end
    end
  end

  // ===============================
  // Load：生成 load_data
  // ===============================
  always @(*) begin
    load_data = 32'b0;

    if (is_load) begin
      if (is_lbu) begin
        case (mem_addr[1:0])
          2'b00: load_data = {24'b0, mem_rdata[7:0]};
          2'b01: load_data = {24'b0, mem_rdata[15:8]};
          2'b10: load_data = {24'b0, mem_rdata[23:16]};
          2'b11: load_data = {24'b0, mem_rdata[31:24]};
          default: load_data = 32'b0;
        endcase
      end else if (is_lw) begin
        load_data = mem_rdata;
      end
    end
  end

endmodule
