module ps2_keyboard(
    input clk, rst, 
    input ps2_clk, ps2_data,
    output reg [7:0] out,
    output reg valid,
    output reg key_pressed
);
    reg [9:0] buffer;
    reg [3:0] count;
    reg [2:0] ps2_clk_sync;
    reg [7:0] last_keycode;
    reg is_released;
    reg expect_release;

    // 同步时钟
    always @(posedge clk) begin
        if (rst) 
            ps2_clk_sync <= 3'b000;
        else 
            ps2_clk_sync <= {ps2_clk_sync[1:0], ps2_clk};
    end

    // 下降沿触发数据采样
    wire sample = ps2_clk_sync[2] & ~ps2_clk_sync[1];

    // 数据接收和处理
    always @(posedge clk) begin
        if (rst) begin
            count <= 0;
            buffer <= 0;
            out <= 0;
            valid <= 0;
            last_keycode <= 0;
            is_released <= 1;
            expect_release <= 0;
            key_pressed <= 0;
        end else begin
            valid <= 0;
            key_pressed <= ~is_released;
            
            if (sample) begin
                if (count == 10) begin
                    // 检查数据有效性
                    if ((buffer[0] == 0) && ps2_data && (^buffer[9:1])) begin
                        // 提取键码
                        out <= buffer[8:1];
                        
                        // 处理按键释放标记
                        if (buffer[8:1] == 8'hF0) begin
                            is_released <= 1;
                            expect_release <= 1;
                        end else if (expect_release) begin
                            expect_release <= 0;
                            last_keycode <= buffer[8:1];
                        end else begin
                            // 只有在按键释放或新按键时才输出有效信号
                            if (is_released || (buffer[8:1] != last_keycode)) begin
                                valid <= 1;
                                last_keycode <= buffer[8:1];
                                is_released <= 0;
                            end
                        end
                    end
                    count <= 0;
                end else begin
                    buffer[count] <= ps2_data;
                    count <= count + 1;
                end
            end
        end
    end
endmodule