module top(
    input clk,
    input rst,
    output [15:0] ledr
);
 
    reg [31:0] count; 
    reg [15:0] led;    
    
 
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            count <= 32'b0;    // 复位时清空计数器
            led <= 16'b0000000000000001; // 初始化，点亮最右边的 LED
        end else begin
            // 计数器控制流水灯的速度
            if (count >= 5000000) begin  // 这里的5000000根据你的时钟频率调整
                count <= 32'b0;  // 计数器达到阈值时重置
                led <= {led[14:0], led[15]}; // 左移操作，最左边的 LED 滚动到右边
            end else begin
                count <= count + 1; // 增加计数器的值
            end
        end
    end
    assign ledr = led; 
endmodule

