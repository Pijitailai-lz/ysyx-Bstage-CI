//LSU(Load-Store Unit): 负责根据控制信号控制存储器, 从存储器中读出数据, 或将数据写入存储器
module LSU (
  input         is_load,
  input         is_store,
  input         is_lbu,
  input         is_lw,
  input         mem_byte,
  input  [31:0] alu_result,
  input  [31:0] rs2_data,
  input         clk,
  input         rst,

  output reg [31:0] load_data
);

  import "DPI-C" function int pmem_read_dpi(input int raddr);
  import "DPI-C" function void pmem_write_dpi(input int waddr, input int wdata, input byte wmask);
  import "DPI-C" function void mtrace(input bit mem_ren, input bit mem_wen, input int mem_addr, input int mem_wdata, input byte wmask);

  reg [31:0] rdata; 
  reg [31:0] mem_wdata;
  reg [3:0]  wmask;

  wire mem_ren, mem_wen;
  wire [31:0] addr ;
  wire [31:0] addr_word ;
  wire [31:0] mem_addr ;
  assign addr      = alu_result;               // byte 地址
  assign addr_word = {alu_result[31:2], 2'b0}; // word 对齐地址

  assign mem_addr = addr_word;
  assign mem_wen  = is_store;
  assign mem_ren  = is_load;

  // Store
  always @(*) begin
    mem_wdata = 32'b0;
    wmask     = 4'b0000;

    if (is_store) begin
      if (mem_byte) begin
        // sb
        case (addr[1:0])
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

  // Load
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
      end
    end
  end

  always @(*) begin
    if (mem_ren)
      rdata = pmem_read_dpi(mem_addr);
    else
      rdata = 32'b0;
  end

  always @(posedge clk) begin
    if (mem_wen) begin
      pmem_write_dpi(mem_addr, mem_wdata, {4'b0, wmask});
    end
  end

  always @(posedge clk) begin
  if (rst) begin
  end else if (mem_ren || mem_wen) begin
    mtrace(mem_ren, mem_wen, mem_addr, mem_wdata,{4'b0, wmask});
  end
end

endmodule

