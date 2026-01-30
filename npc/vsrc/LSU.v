//LSU(Load-Store Unit): 负责根据控制信号控制存储器, 从存储器中读出数据, 或将数据写入存储器
module LSU (
  input         is_load,
  input         is_store,
  input         is_lbu,
  input         is_lw,
  input         is_lh,
  input         is_lhu,
  input         is_sb,
  input         is_sw,
  input         is_sh,
  input         is_lb,
  input  [31:0] alu_result,
  input  [31:0] rs2_data,
  input         clk,
  input         rst,

  output reg [31:0] load_data,
  output        mem_ren,
  output        mem_wen,
  output [31:0] mem_addr,
  output reg [31:0] mem_wdata,
  output  [7:0] mem_wmask
  );

  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);

  reg [31:0] rdata; 
  reg [3:0]  wmask;

  wire [31:0] addr ;
  assign addr      = alu_result;               // byte 地址
  assign mem_addr = {alu_result[31:2], 2'b0}; // word 对齐地址

  assign mem_wen  = is_store;
  assign mem_ren  = is_load;

  // Store
  always @(*) begin
    mem_wdata = 32'b0;
    wmask     = 4'b0000;

    if (is_store) begin
      if (is_sb) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0001; mem_wdata = rs2_data << 0;  end
          2'b01: begin wmask = 4'b0010; mem_wdata = rs2_data << 8;  end
          2'b10: begin wmask = 4'b0100; mem_wdata = rs2_data << 16; end
          2'b11: begin wmask = 4'b1000; mem_wdata = rs2_data << 24; end
        endcase
      end else if(is_sw) begin
        wmask     = 4'b1111;
        mem_wdata = rs2_data;
      end else if(is_sh) begin
        case (addr[1:0])
          2'b00: begin wmask = 4'b0011; mem_wdata = rs2_data;  end
          2'b10: begin wmask = 4'b1100; mem_wdata = rs2_data << 16; end
          default: begin wmask = 4'b0000; mem_wdata = 32'b0;   end
        endcase
      end
    end
  end

  assign mem_wmask = {4'b0, wmask};

  // Load
  always @(*) begin
    if (mem_ren)
      rdata = pmem_read_dpi(mem_addr);
    else
      rdata = 32'b0;
  end

  always @(*) begin
    load_data = 32'b0;

    if (is_load) begin
      if (is_lbu) begin
        case (addr[1:0])
          2'b00: load_data = {24'b0, rdata[7:0]};
          2'b01: load_data = {24'b0, rdata[15:8]};
          2'b10: load_data = {24'b0, rdata[23:16]};
          2'b11: load_data = {24'b0, rdata[31:24]};
        endcase
      end else if (is_lw) begin
        load_data = rdata;
      end else if (is_lh) begin
        case (addr[1:0])
          2'b00: load_data = {{16{rdata[15]}}, rdata[15:0]};
          2'b10: load_data = {{16{rdata[31]}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if (is_lhu) begin
        case (addr[1:0])
          2'b00: load_data = {{16{1'b0}}, rdata[15:0]};
          2'b10: load_data = {{16{1'b0}}, rdata[31:16]};
          default: load_data = 32'b0;
        endcase
      end else if(is_lb) begin
        case (addr[1:0])
          2'b00: load_data = {{24{rdata[7]}}, rdata[7:0]};
          2'b01: load_data = {{24{rdata[15]}}, rdata[15:8]};
          2'b10: load_data = {{24{rdata[23]}}, rdata[23:16]};
          2'b11: load_data = {{24{rdata[31]}}, rdata[31:24]};
        endcase
      end
    end
  end

  always @(posedge clk) begin
    if (mem_wen) begin
      pmem_write_dpi(mem_addr, mem_wdata, {4'b0, wmask});
    end
  end

endmodule

