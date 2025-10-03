module ps2_keyboard(
    input clk, clrn, ps2_clk, ps2_data,
    input nextdata_n,
    output [7:0] data,
    output reg ready,
    output reg overflow,
    output key_released  // 按键松开标志
);
    reg [9:0] buffer;        // 存储10位数据帧
    reg [7:0] fifo[7:0];     // 8级FIFO缓冲区
    reg [2:0] w_ptr, r_ptr;  // FIFO读写指针
    reg [3:0] count;         // 数据位计数器
    reg [2:0] ps2_clk_sync;  // 时钟同步寄存器
    reg has_valid_data;      // 标记FIFO中是否有未读数据

    // 同步PS/2时钟并检测下降沿
    always @(posedge clk) begin
        ps2_clk_sync <= {ps2_clk_sync[1:0], ps2_clk};
    end
    wire sampling = ps2_clk_sync[2] & ~ps2_clk_sync[1];

    // 主控制逻辑
    always @(posedge clk) begin
        if (clrn == 0) begin 
            // 复位初始化
            count <= 0; 
            w_ptr <= 0; 
            r_ptr <= 0; 
            overflow <= 0; 
            ready <= 0;
            has_valid_data <= 1'b0;
        end else begin
            // 处理数据读取
            if (ready) begin 
                if (nextdata_n == 1'b0) begin 
                    r_ptr <= r_ptr + 3'b1;
                    if (w_ptr == (r_ptr + 1'b1)) 
                        ready <= 1'b0;
                    // 更新有效数据标记
                    has_valid_data <= (w_ptr != (r_ptr + 1'b1));
                end
            end
            
            // 处理数据接收
            if (sampling) begin
                if (count == 4'd10) begin
                    // 验证数据帧（起始位、停止位、奇偶校验）
                    if ((buffer[0] == 0) && (ps2_data) && (^buffer[9:1])) begin      
                        fifo[w_ptr] <= buffer[8:1];  // 存储扫描码
                        w_ptr <= w_ptr + 3'b1;
                        ready <= 1'b1;
                        overflow <= overflow | (r_ptr == (w_ptr + 3'b1));
                        has_valid_data <= 1'b1;  // 标记有有效数据
                        $display("receive %x", buffer[8:1]);
                    end
                    count <= 0;     // 准备接收下一帧
                end else begin
                    buffer[count] <= ps2_data;  // 存储数据位
                    count <= count + 3'b1;
                end
            end
        end
    end
    
    assign data = fifo[r_ptr];  // 输出当前数据
    assign key_released = ~has_valid_data;  // 无有效数据时视为按键松开
endmodule
