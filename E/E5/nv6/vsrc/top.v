module top(
    input  clk,          
    input  rst,    
    input  button,      
    output [6:0] seg_out1,
    output [6:0] seg_out2  
);
    reg [24:0] clk_div;  
    reg clk_1hz;
    
    always @(posedge clk or posedge rst) begin
        if (rst) begin
            clk_div <= 25'd0;
            clk_1hz <= 1'b0;
        end else begin
            if (clk_div >= 25'd4_999_999) begin
                clk_div <= 25'd0;
                clk_1hz <= ~clk_1hz;  
            end else begin
                clk_div <= clk_div + 1'b1;
            end
        end
    end
    
    reg running;
    always @(posedge clk_1hz or posedge rst) begin
        if (rst) begin
            running <= 1'b0;
        end else if (button) begin
            running <= 1'b1;
        end
    end

    reg [7:0] lfsr;

    always @(posedge clk_1hz or posedge rst) begin  
        if (rst) begin
            lfsr <= 8'b00000001;
        end else if (running) begin
            lfsr <= {lfsr[4] ^ lfsr[3] ^ lfsr[2] ^ lfsr[0], lfsr[7:1]};
        end
    end

byte_to_2hex_7seg x(lfsr, seg_out1, seg_out2);
    
   

endmodule
