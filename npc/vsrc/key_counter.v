// 按键计数模块
module key_counter(
    input clk,
    input rst, 
    input key_valid,
    output reg [7:0] count 
);
    reg key_valid_prev; 
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            count <= 8'd0;           
            key_valid_prev <= 1'b0;
        end else begin
            key_valid_prev <= key_valid;
            if (key_valid && !key_valid_prev) begin
                count <= count + 8'd1;
            end
        end
    end
endmodule