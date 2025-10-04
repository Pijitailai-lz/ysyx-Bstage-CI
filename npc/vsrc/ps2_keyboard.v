module ps2_keyboard(
    input clk, rst, ps2_clk, ps2_data,
    output reg [7:0] out,         // 输出键码
    output reg valid,              // 键码有效信号（仅首次按下时为1）
    output reg key_pressed         // 新增：按键按下状态信号
);
    reg [9:0] buffer;             // 存储10位数据帧（1起始+8数据+1校验）
    reg [3:0] count;              // 数据位计数器
    reg [2:0] ps2_clk_sync;       // 同步PS/2时钟信号
    reg [7:0] current_pressed_key;// 记录当前按下的键码
    reg is_key_released;          // 标记按键是否已松开
    reg next_is_release;          // 标记下一个键码是松开键码

    // 同步PS/2时钟并检测下降沿（PS/2数据在时钟下降沿有效）
    always @(posedge clk) begin
        if (rst) begin
            ps2_clk_sync <= 3'b000;
        end else begin
            ps2_clk_sync <= {ps2_clk_sync[1:0], ps2_clk};
        end
    end

    // 检测PS/2时钟的下降沿（用于采样数据）
    wire sampling = ps2_clk_sync[2] & ~ps2_clk_sync[1];

    // 数据接收与处理逻辑
    always @(posedge clk) begin
        if (rst) begin
            count <= 4'd0;
            buffer <= 10'd0;
            out <= 8'd0;
            valid <= 1'b0;
            current_pressed_key <= 8'd0;
            is_key_released <= 1'b1;  // 初始状态：按键松开
            next_is_release <= 1'b0;  // 复位标记
            key_pressed <= 1'b0;      // 复位时按键未按下
        end else begin
            valid <= 1'b0;  // 默认无效，仅在有效时短暂置1
            key_pressed <= ~is_key_released; // 按键按下状态
            
            if (sampling) begin  // 时钟下降沿采样数据
                if (count == 4'd10) begin  // 已接收完整10位数据
                    // 校验数据有效性（起始位0 + 停止位1 + 奇校验正确）
                    if ((buffer[0] == 0) && ps2_data && (^buffer[9:1])) begin
                        out <= buffer[8:1];  // 提取8位键码
                        
                        // 检测"松开扫描码"（PS/2协议：0xF0后接原键码表示松开）
                        if (buffer[8:1] == 8'hF0) begin
                            is_key_released <= 1'b1;  // 标记为已松开
                            next_is_release <= 1'b1;  // 标记下一个键码是松开键码
                        end else if (next_is_release) begin
                            // 松开码后的键码（不触发valid）
                            next_is_release <= 1'b0;  // 清除标记
                            current_pressed_key <= buffer[8:1];  // 更新当前按键
                        end else begin
                            // 仅在以下两种情况输出有效信号：
                            // 1. 按键已松开后再次按下
                            // 2. 按下了与当前不同的新键
                            if (is_key_released || (buffer[8:1] != current_pressed_key)) begin
                                valid <= 1'b1;  // 输出有效信号（单周期）
                                current_pressed_key <= buffer[8:1];  // 更新当前按键
                                is_key_released <= 1'b0;  // 标记为已按下
                            end
                        end
                    end
                    count <= 4'd0;  // 重置计数器，准备接收下一帧
                end else begin
                    buffer[count] <= ps2_data;  // 存储当前数据位
                    count <= count + 4'd1;      // 计数器递增
                end
            end
        end
    end
endmodule