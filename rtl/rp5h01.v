//////////
// rp5h01
   
// mame format is all bits inverted and bits reversed for each byte.  
 
module rp5h01 (
    input clk, 
    input reset1,         // Reset signal (/RESET)
    input CEn,            // Chip enable (/CE)
    input dataclk,        // Data clock (DATA CLOCK)
    input test,           // Counter mode select (6-bit or 7-bit)
    output data_out,      // Data output
    output counter_a5,    // Counter A5 output
	 //added
	 input [7:0] keyq,
	 output[6:0] counter_masked	 
);

reg [6:0] counter;

// 7-bit counter for 6/7-bit modes. TEST = 0 for 6bit, TEST = 1 7bit
wire [6:0] counter_mask = test ? 7'b1111111 : 7'b0111111; // count 0-63 in 6bit mode, 0-127 in 7bit mode

// Data output and A5 output
assign counter_masked = counter & counter_mask;	 
assign counter_a5 = !CEn ? counter_masked[5] : 1'b1;//1'bz;

reg dataclk_last;

always @(posedge clk) begin
    if (reset1) begin
        counter <= 7'd0;
    end else begin
        dataclk_last <= dataclk;
        if (dataclk_last && !dataclk) begin 
            if (!CEn) begin
                counter <= counter + 1'b1;
            end
        end
    end
end

wire [7:0] current_byte = !CEn ? keyq : 8'hFF;//inverted

assign data_out = ~current_byte[~counter_masked[2:0]];//inverted  for mame style dumps

endmodule
