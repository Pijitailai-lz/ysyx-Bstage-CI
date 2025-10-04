module seven_seg_decoder(
    input clk,
    input rst,          // 高电平复位
    input [3:0] data,   // 输入4位数据（0~F）
    input enable,       // 新增：使能信号
    output reg [6:0] seg// 7段数码管输出（共阳极，低位到高位对应a~g）
);

always @(posedge clk or posedge rst) begin
    if (rst) begin
        seg <= 7'b1111111;  // 复位时所有段熄灭（共阳极高电平熄灭）
    end else if (!enable) begin
        seg <= 7'b1111111;  // 使能无效时熄灭
    end else begin
        case(data)
            4'h0: seg <= 7'b0000001;  
            4'h1: seg <= 7'b1001111;  
            4'h2: seg <= 7'b0010010; 
            4'h3: seg <= 7'b0000110;  
            4'h4: seg <= 7'b1001100;  
            4'h5: seg <= 7'b0100100;  
            4'h6: seg <= 7'b0100000;  
            4'h7: seg <= 7'b0001111;  
            4'h8: seg <= 7'b0000000;  
            4'h9: seg <= 7'b0000100;  
            4'hA: seg <= 7'b0001000;  
            4'hB: seg <= 7'b1100000;  
            4'hC: seg <= 7'b0110001;  
            4'hD: seg <= 7'b1000010;  
            4'hE: seg <= 7'b0110000;  
            4'hF: seg <= 7'b0111000;  
            default: seg <= 7'b1111111;  
        endcase
    end
end

endmodule