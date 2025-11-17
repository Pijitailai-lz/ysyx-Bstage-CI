// 七段数码管译码器模块
module seven_seg_decoder(
    input clk,                      
    input rst,                    
    input [3:0] data,            
    input enable,             
    output reg [6:0] segs
);
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            seg <= 7'b1111111;  
        end else if (!enable) begin
            seg <= 7'b1111111;  
        end else begin
            case(data)
                4'h0: seg <= 7'b0000001;  // 显示"0"
                4'h1: seg <= 7'b1001111;  // 显示"1"
                4'h2: seg <= 7'b0010010;  // 显示"2"
                4'h3: seg <= 7'b0000110;  // 显示"3"
                4'h4: seg <= 7'b1001100;  // 显示"4"
                4'h5: seg <= 7'b0100100;  // 显示"5"
                4'h6: seg <= 7'b0100000;  // 显示"6"
                4'h7: seg <= 7'b0001111;  // 显示"7"
                4'h8: seg <= 7'b0000000;  // 显示"8"
                4'h9: seg <= 7'b0000100;  // 显示"9"
                
                4'hA: seg <= 7'b0001000;  // 显示"A"
                4'hB: seg <= 7'b1100000;  // 显示"B"
                4'hC: seg <= 7'b0110001;  // 显示"C"
                4'hD: seg <= 7'b1000010;  // 显示"D"
                4'hE: seg <= 7'b0110000;  // 显示"E"
                4'hF: seg <= 7'b0111000;  // 显示"F"
                
                default: seg <= 7'b1111111;  // 所有段熄灭
            endcase
        end
    end

endmodule