module encode83(
  input  [7:0] x,
  output reg [2:0] y,
  output [3:0] y1 
);


always @(x) begin
    casez (x)
        8'b00000001          : y = 3'b000;
        8'b0000001?          : y = 3'b001; // 2-3（bit1固定为1，bit0任意）
        8'b000001??          : y = 3'b010; // 4-7（bit2固定为1，bit1-0任意）
        8'b00001???          : y = 3'b011; // 8-15（bit3固定为1，bit2-0任意）
        8'b0001????          : y = 3'b100; // 16-31（bit4固定为1，bit3-0任意）
        8'b001?????          : y = 3'b101; // 32-63（bit5固定为1，bit4-0任意）
        8'b01??????          : y = 3'b110; // 64-127（bit6固定为1，bit5-0任意）
        8'b1???????          : y = 3'b111; // 128-255（bit7固定为1，bit6-0任意）
        default              : y = 3'b000;
    endcase
end


assign y1 = {1'b0, y[2:0]};

endmodule


module top(
  input [7:0] x,
  output [6:0] seg_out
);


wire [2:0] y;
wire [3:0] y1;


encode83 encoder_inst(
  .x(x),
  .y(y),
  .y1(y1)
);


bcd7seg seg_inst(
  .b(y1),         
  .reg_out(seg_out)
);

endmodule


module bcd7seg(
  input  [3:0] b,      
  output reg [6:0] reg_out
);

always @(*) begin
  case(b)
    4'd0: reg_out = 7'b0000001;  
    4'd1: reg_out = 7'b1001111;  
    4'd2: reg_out = 7'b0010010;
    4'd3: reg_out = 7'b0000110;  
    4'd4: reg_out = 7'b1001100; 
    4'd5: reg_out = 7'b0100100;  
    4'd6: reg_out = 7'b0100000;  
    4'd7: reg_out = 7'b0001111; 
    4'd8: reg_out = 7'b0000000;  
    4'd9: reg_out = 7'b0000100;  
    default: reg_out = 7'b1111110; 
  endcase
end

endmodule
