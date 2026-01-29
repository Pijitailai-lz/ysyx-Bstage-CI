//WBU(WriteBack Unit): 将数据写入寄存器, 并更新PC
module WBU (
  input        clk,
  input        rst,
  input [4:0]  rd,

  input        is_add,
  input        is_addi,
  input        is_lui,
  input        is_load,
  input        is_jalr,
  input        is_ebreak,
  input        is_auipc,
  input        is_jal,
  input        is_sub,
  input        is_sltiu,
  input [31:0] alu_result,
  input [31:0] load_data,
  input [31:0] current_pc,
  input [31:0] ebreak_code,

  output [31:0] next_pc,
  output [31:0] write_data,
  output        write_en
);
  import "DPI-C" function void notify_ebreak(input int ebreak_code,input int pc);

  // 写回数据选择
  assign write_data =
      (is_jal || is_jalr) ? (current_pc + 4) :
      is_load ? load_data :
                alu_result;

  // 写使能
  assign write_en =
    !is_ebreak &&
    (rd != 5'd0) &&
    (is_add || is_addi || is_lui || is_load || is_jalr || is_auipc || is_jal || is_sub||is_sltiu);


  // PC更新
  assign next_pc =
    is_ebreak ? current_pc :             
    is_jalr   ? (alu_result & 32'hfffffffe) :
    is_jal    ?  alu_result:
                (current_pc + 4);

  always @(posedge clk) begin
        if (is_ebreak && !rst) begin 
            notify_ebreak(ebreak_code,current_pc);
        end
    end


endmodule
