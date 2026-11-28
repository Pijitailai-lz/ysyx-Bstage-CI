`include "NPC_defines.v"

module ysyx_25110284_LoadStoreData (
  input inst_decode_bundle_t idu_bundle,
  input [31:0] addr,
  input [31:0] rs2_data,
  input [31:0] rdata,

  output reg [31:0] load_data,
  output reg [31:0] store_data,
  output reg  [3:0] wmask
);

  // Load数据格式化：总线返回32位字，根据地址选择字段并扩展。
  always @(*) begin
    load_data = 32'b0;
    if (idu_bundle.is_load) begin
      if (idu_bundle.is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, rdata[7:0]};
          2'b01: load_data = {24'b0, rdata[15:8]};
          2'b10: load_data = {24'b0, rdata[23:16]};
          2'b11: load_data = {24'b0, rdata[31:24]};
        endcase
      end else if (idu_bundle.is_lw) begin
        load_data = rdata;
      end else if (idu_bundle.is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{rdata[15]}}, rdata[15:0]};
          2'b10: load_data = {{16{rdata[31]}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (idu_bundle.is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{rdata[7]}}, rdata[7:0]};
          2'b01: load_data = {{24{rdata[15]}}, rdata[15:8]};
          2'b10: load_data = {{24{rdata[23]}}, rdata[23:16]};
          2'b11: load_data = {{24{rdata[31]}}, rdata[31:24]};
        endcase
      end
    end
  end

  // Store数据格式化：生成WDATA和字节使能。
  always @(*) begin
    store_data = 32'b0;
    wmask = 4'b0000;
    if (idu_bundle.is_store) begin
      if (idu_bundle.is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; store_data = rs2_data << 0; end
          2'b01: begin wmask = 4'b0010; store_data = rs2_data << 8; end
          2'b10: begin wmask = 4'b0100; store_data = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; store_data = rs2_data << 24; end
        endcase
      end else if (idu_bundle.is_sw) begin
        wmask = 4'b1111;
        store_data = rs2_data;
      end else if (idu_bundle.is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; store_data = rs2_data; end
          2'b10: begin wmask = 4'b1100; store_data = rs2_data << 16; end
          default: begin wmask = 4'b0000; store_data = 32'b0; end
        endcase
      end
    end
  end

endmodule
