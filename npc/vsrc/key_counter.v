module key_counter(
    input clk,
    input rst,          // 高电平复位
    input key_valid,    // 来自PS/2模块的有效信号
    output reg [7:0] count  // 按键计数结果
);
    reg key_valid_prev;  // 上一周期的有效信号状态

    always @(posedge clk or posedge rst) begin
        if (rst) begin
            count <= 8'd0;           // 复位时计数清零
            key_valid_prev <= 1'b0;
        end else begin
            key_valid_prev <= key_valid;  // 更新上一周期状态
            
            // 检测到有效信号的上升沿（从0→1）时计数+1
            // 配合PS/2模块，此时一定是"首次按下"或"新键按下"
            if (key_valid && !key_valid_prev) begin
                count <= count + 8'd1;
            end
        end
    end
endmodule
    