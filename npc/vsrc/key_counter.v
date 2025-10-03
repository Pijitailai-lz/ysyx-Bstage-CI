module key_counter(
    input clk,
    input resetn,         // 复位信号（低电平有效）
    input key_valid,      // 键盘数据有效信号（来自PS/2模块的ready）
    output reg [7:0] key_count  // 按键总次数
);
    reg key_valid_prev;  // 上一周期的key_valid状态
    reg key_pressed;     // 记录当前是否处于按下状态

    always @(posedge clk or negedge resetn) begin
        if (!resetn) begin
            key_valid_prev <= 1'b0;
            key_count <= 8'h00;
            key_pressed <= 1'b0;
        end else begin
            key_valid_prev <= key_valid;
            
            // 检测按键按下（上升沿且未处于按下状态）
            if (key_valid && !key_valid_prev && !key_pressed) begin
                key_count <= key_count + 1'b1;
                key_pressed <= 1'b1;  // 标记为已按下
            end
            
            // 检测按键松开（下降沿）
            if (!key_valid && key_valid_prev) begin
                key_pressed <= 1'b0;  // 标记为已松开
            end
        end
    end
endmodule
