//============================================================================
// Countertop LED board overlay.
//
// The PlayChoice-10 countertop (PCK1) has a 4-digit green 7-segment display
// above the screen (PCK-01-LED: four 74HC4511 BCD latches written by the Z80,
// see PCside.v ledDigits). This draws those four digits as LEDs in a small
// dark panel at the top centre of the picture, in green like the original.
//
// Segments follow the 74HC4511: 6 has no top bar, 9 no bottom bar, codes
// 10-15 are blank. Unlit segments are drawn dim, like a real display.
//
//// Each digit is 8 x 14 pixels with 2-pixel segments, 4 pixels apart; the
//// panel is 52 x 20 at (X0 - 4, y0 - 3). X0 / y0 count active pixels / lines.
// Each digit is 6 x 12 pixels with 2-pixel segments, 4 pixels apart (10-pixel
// pitch, 36 pixels for all four), scaled from a photo of a real countertop:
// about 33 x 12 game pixels against the Channel Select menu text. The panel
// is 44 x 18 at (X0 - 4, y0 - 3), centred on the 256-pixel line with X0 = 110.
// X0 / y0 count active pixels / lines.
//
// y0 is an input because the two pictures sit differently on a CRT: the first
// active line comes 24 lines after vsync on the Z80 screen but only 17 on the
// NES, whose top lines a CRT hides in overscan. The top level uses 5 for the
// Z80 screen and 12 for the NES, the same scanline after vsync (29) for both.
//============================================================================
module led_overlay #(
	//parameter X0 = 106             // left edge of the first digit
	parameter X0 = 110             // left edge of the first digit (panel centred on 256)
	//parameter Y0 = 5               // top of the digits
)(
	input         clk,
	input         ce_pix,          // pixel strobe of the picture being shown
	input         hblank,
	input         vblank,
	input         enable,
	input  [15:0] digits,          // BCD, MSD in [15:12]
	input   [8:0] y0,              // top of the digits, in active lines
	input  [23:0] rgb_in,
	output [23:0] rgb_out
);

// position in the active picture
reg       ce_d, hb_d;
reg [8:0] x, y;

always @(posedge clk) begin
	ce_d <= ce_pix;
	if (ce_pix & ~ce_d) begin
		hb_d <= hblank;
		if (hblank) x <= 9'd0;
		else        x <= x + 9'd1;
		if (vblank)             y <= 9'd0;
		else if (hblank & ~hb_d) y <= y + 9'd1;   // end of an active line
	end
end

// 74HC4511 segments {g,f,e,d,c,b,a}
function [6:0] seg7(input [3:0] v);
	case (v)
		4'd0: seg7 = 7'b0111111;
		4'd1: seg7 = 7'b0000110;
		4'd2: seg7 = 7'b1011011;
		4'd3: seg7 = 7'b1001111;
		4'd4: seg7 = 7'b1100110;
		4'd5: seg7 = 7'b1101101;
		4'd6: seg7 = 7'b1111100;    // no top bar
		4'd7: seg7 = 7'b0000111;
		4'd8: seg7 = 7'b1111111;
		4'd9: seg7 = 7'b1100111;    // no bottom bar
		default: seg7 = 7'b0000000; // 10-15: blank
	endcase
endfunction

// which digit, and the pixel inside it
wire [9:0] rx = {1'b0, x} - X0;              // relative to the first digit
wire [9:0] ry = {1'b0, y} - {1'b0, y0};
//wire       in_panel = (x >= X0 - 4) && (x < X0 + 48) && ({1'b0, y} + 10'd3 >= {1'b0, y0}) && ({1'b0, y} < {1'b0, y0} + 10'd17);
//// 12-pixel pitch: digit = rx / 12, column = rx % 12
//wire [1:0] dsel = (rx < 12) ? 2'd0 : (rx < 24) ? 2'd1 : (rx < 36) ? 2'd2 : 2'd3;
//wire [3:0] lx   = rx - {dsel, 3'b000} - {dsel, 2'b00};   // rx - 12 * dsel
//wire [3:0] ly   = ry[3:0];
//wire       in_digit = (rx < 48) && (lx < 8) && (ry < 14);
wire       in_panel = (x >= X0 - 4) && (x < X0 + 40) && ({1'b0, y} + 10'd3 >= {1'b0, y0}) && ({1'b0, y} < {1'b0, y0} + 10'd15);
// 10-pixel pitch: digit = rx / 10, column = rx % 10
wire [1:0] dsel = (rx < 10) ? 2'd0 : (rx < 20) ? 2'd1 : (rx < 30) ? 2'd2 : 2'd3;
wire [3:0] lx   = rx - {dsel, 3'b000} - {dsel, 1'b0};    // rx - 10 * dsel
wire [3:0] ly   = ry[3:0];
wire       in_digit = (rx < 40) && (lx < 6) && (ry < 12);

wire [3:0] dval = (dsel == 2'd0) ? digits[15:12] :
                  (dsel == 2'd1) ? digits[11:8]  :
                  (dsel == 2'd2) ? digits[7:4]   : digits[3:0];
wire [6:0] lit  = seg7(dval);

//// segment shapes inside the 8 x 14 cell
//wire hx = (lx >= 1) && (lx <= 6);            // horizontal bars
//wire s_a = hx && (ly <= 1);
//wire s_g = hx && (ly == 6 || ly == 7);
//wire s_d = hx && (ly >= 12);
//wire s_f = (lx <= 1) && (ly >= 1) && (ly <= 6);
//wire s_e = (lx <= 1) && (ly >= 7) && (ly <= 12);
//wire s_b = (lx >= 6) && (ly >= 1) && (ly <= 6);
//wire s_c = (lx >= 6) && (ly >= 7) && (ly <= 12);
// segment shapes inside the 6 x 12 cell
wire hx = (lx >= 1) && (lx <= 4);            // horizontal bars
wire s_a = hx && (ly <= 1);
wire s_g = hx && (ly == 5 || ly == 6);
wire s_d = hx && (ly >= 10);
wire s_f = (lx <= 1) && (ly >= 1) && (ly <= 5);
wire s_e = (lx <= 1) && (ly >= 6) && (ly <= 10);
wire s_b = (lx >= 4) && (ly >= 1) && (ly <= 5);
wire s_c = (lx >= 4) && (ly >= 6) && (ly <= 10);

wire on_seg  = in_digit && (s_a | s_b | s_c | s_d | s_e | s_f | s_g);
wire seg_lit = in_digit && ((s_a & lit[0]) | (s_b & lit[1]) | (s_c & lit[2]) | (s_d & lit[3]) |
                            (s_e & lit[4]) | (s_f & lit[5]) | (s_g & lit[6]));

assign rgb_out = !enable || !in_panel ? rgb_in :
                 //seg_lit ? 24'hFF2A1A :      // lit segment (red)
                 //on_seg  ? 24'h3A0A06 :      // unlit segment
                 //          24'h0C0202;       // panel
                 seg_lit ? 24'h5CFF3C :      // lit segment: green, like the countertop's LEDs
                 on_seg  ? 24'h0E300C :      // unlit segment
                           24'h020A02;       // panel

endmodule
