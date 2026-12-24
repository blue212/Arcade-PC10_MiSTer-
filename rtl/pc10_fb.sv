// PlayChoice-10 dual-screen framebuffer (HDMI)

module pc10_fb
(
	input         clk_vid,
	input         clk_mem,
	input         reset,

	// NES
	input  [23:0] rgb1,
	input         ce_pix1,
	input         hblank1,
	input         vblank1,

	// PC10
	input  [23:0] rgb2,
	input         ce_pix2,
	input         hblank2,
	input         vblank2,

	input         vertical,
	input         horizontal,
	input         screenswap,
	input         divider,
	input         keepAR,
	input         rotate,
	input         rotate_ccw,   // 0 = CW, 1 = CCW

	input         FB_VBL,       // HDMI scaler's vertical blank (1 = blanking)

	output [31:0] FB_BASE,
	output [11:0] FB_WIDTH,
	output [11:0] FB_HEIGHT,
	output  [4:0] FB_FORMAT,
	output [13:0] FB_STRIDE,

	output        DDRAM_CLK,
	input         DDRAM_BUSY,
	output  [7:0] DDRAM_BURSTCNT,
	output [28:0] DDRAM_ADDR,
	input  [63:0] DDRAM_DOUT,
	input         DDRAM_DOUT_READY,
	output        DDRAM_RD,
	output [63:0] DDRAM_DIN,
	output  [7:0] DDRAM_BE,
	output        DDRAM_WE
);

localparam [27:0] LINE_BYTES = 28'd768;      // 256 pixels x 3 bytes
localparam [27:0] NES_BYTES  = 28'd184320;   // 240 lines
//localparam [27:0] PC_BYTES   = 28'd172032;   // 224 lines
localparam [27:0] PC_BYTES   = 28'd184320;   // 240 lines (224 + 2 x PAD_LINES)
localparam  [8:0] PAD_LINES  = 9'd8;         // (240 - 224) / 2

reg  [1:0] wbuf, rbuf, dbuf;        // 1 MB buffers: being written / last finished / on HDMI
//reg  [7:0] cnt, cnt2;               // beats sent this line; 96 = idle
reg  [8:0] cnt, cnt2;               // bit 8 = idle

// Geometry. Keep Aspect Ratio: a split layout becomes 512x480 (shown 4:3),
// side by side in lines 120-359, stacked in columns 128-383.
wire rot   = rotate && (vertical || horizontal);
wire kar   = keepAR && (vertical || horizontal) && !rot;
wire kar_h = kar && horizontal;
wire kar_v = kar && vertical;

assign FB_WIDTH  = rot ? (vertical ? 12'd480 : 12'd240) :
                   (horizontal || kar_v) ? 12'd512 : 12'd256;
assign FB_HEIGHT = rot ? (vertical ? 12'd256 : 12'd512) :
                   (vertical || kar_h) ? 12'd480 : 12'd240;
assign FB_FORMAT = rot ? 5'b00110 : 5'b00101;    // 32 / 24 bpp
assign FB_STRIDE = rot ? 14'd2048 : 14'd0;       // 0 = packed
assign FB_BASE   = {10'h0C0, dbuf, 20'h00000};

// Bytes per line = FB_WIDTH * 3
wire [27:0] line_step = (horizontal || kar_v) ? 28'd1536 : LINE_BYTES;

// Each screen's first line. With no split the hidden one is parked past the end.
//wire [27:0] frame_base1 = vertical   ? (screenswap ? 28'd0     : PC_BYTES)      // NES
//                        : horizontal ? (screenswap ? 28'd0     : LINE_BYTES)
//                        :              (screenswap ? NES_BYTES : 28'd0);
//
//wire [27:0] frame_base2 = vertical   ? (screenswap ? NES_BYTES  : 28'd0)        // PC10
//                        : horizontal ? (screenswap ? LINE_BYTES : 28'd0)
//                        :              (screenswap ? 28'd0      : NES_BYTES);
localparam [27:0] KAR_TOP  = 28'd184320;   // 120 lines x 1536: side by side, the screens start at line 120
localparam [27:0] KAR_LEFT = 28'd384;      // 128 pixels x 3: stacked, the screens start at column 128
localparam [27:0] KAR_LOW  = 28'd369024;   // 240 lines x 1536 + 384: stacked, the lower screen

wire [27:0] frame_base1 = kar_h      ? KAR_TOP + (screenswap ? 28'd0 : LINE_BYTES)   // NES
                        : kar_v      ? (screenswap ? KAR_LEFT  : KAR_LOW)
                        : vertical   ? (screenswap ? 28'd0     : PC_BYTES)
                        : horizontal ? (screenswap ? 28'd0     : LINE_BYTES)
                        :              (screenswap ? NES_BYTES : 28'd0);

wire [27:0] frame_base2 = kar_h      ? KAR_TOP + (screenswap ? LINE_BYTES : 28'd0)   // PC10
                        : kar_v      ? (screenswap ? KAR_LOW    : KAR_LEFT)
                        : vertical   ? (screenswap ? NES_BYTES  : 28'd0)
                        : horizontal ? (screenswap ? LINE_BYTES : 28'd0)
                        :              (screenswap ? 28'd0      : NES_BYTES);

// Divider (2 black lines / columns) on the second screen
wire div1 = divider && !screenswap;
wire div2 = divider &&  screenswap;

// PC10 padding to 240 lines: the first and last PAD_LINES of its (measured)
// vertical blanking are captured as black.

wire pad2 = 1'b1;

reg        old_hb2, old_vb2;
reg  [8:0] vbl_line;     // blank lines completed in this vertical blanking
reg  [8:0] vbl_len;      // blank lines counted in the previous one

always @(posedge clk_vid) begin
	old_hb2 <= hblank2;
	old_vb2 <= vblank2;
	if (vblank2 && hblank2 && !old_hb2) vbl_line <= vbl_line + 1'd1;
	if (vblank2 && !old_vb2) vbl_line <= 9'd0;
	if (!vblank2 && old_vb2) vbl_len  <= vbl_line;
	if (reset) begin
		vbl_line <= 9'd0;
		vbl_len  <= 9'd0;
	end
end

wire [8:0] pad_top_start = (vbl_len > PAD_LINES) ? (vbl_len - PAD_LINES) : 9'd0;
wire       in_pad2       = pad2 && vblank2 && (vbl_line < PAD_LINES || vbl_line >= pad_top_start);

// Blanking as the engine sees it
wire        vbl1 = vblank1;
wire        vbl2 = vblank2 && !in_pad2;
wire [23:0] rgb2_eff = vblank2 ? 24'h0 : rgb2;

wire vid_active1 = !hblank1 && !vbl1;
wire vid_active2 = !hblank2 && !vbl2;

// Line capture (clk_vid) -> dual-clock line RAMs

wire [9:0] wr_addr1, wr_addr2;
wire [7:0] wr_data1, wr_data2;
wire       wr_en1,   wr_en2;
wire [9:0] px_addr1, px_addr2;
wire [23:0] px_rgb1, px_rgb2;
wire       px_en1,   px_en2;

pc10_fb_capture cap1
(
	.clk(clk_vid),
	.reset(reset),
	.rgb(rgb1),
	.ce_pix(ce_pix1),
	.active(vid_active1),
	.vblank(vbl1),
	.div_cols(div1 && horizontal),
	.div_lines(div1 && vertical),
	.wr_addr(wr_addr1),
	.wr_data(wr_data1),
	.wr_en(wr_en1),
	.px_addr(px_addr1),
	.px_rgb(px_rgb1),
	.px_en(px_en1)
);

pc10_fb_capture cap2
(
	.clk(clk_vid),
	.reset(reset),
	.rgb(rgb2_eff),
	.ce_pix(ce_pix2),
	.active(vid_active2),
	.vblank(vbl2),
	.div_cols(div2 && horizontal),
	.div_lines(div2 && vertical),
	.wr_addr(wr_addr2),
	.wr_data(wr_data2),
	.wr_en(wr_en2),
	.px_addr(px_addr2),
	.px_rgb(px_rgb2),
	.px_en(px_en2)
);

wire [63:0] fb_data1, fb_data2;

lineramDP lineram1 (
	.wrclock(clk_vid),
	.data(wr_data1),
	.wraddress(wr_addr1),
	.wren(wr_en1),
	.rdclock(clk_mem),
	.rdaddress(cnt[6:0]),
	.q(fb_data1)
);

lineramDP lineram2 (
	.wrclock(clk_vid),
	.data(wr_data2),
	.wraddress(wr_addr2),
	.wren(wr_en2),
	.rdclock(clk_mem),
	.rdaddress(cnt2[6:0]),
	.q(fb_data2)
);

// Rotation: two source lines per 256 beats
reg   [6:0] pair1, pair2;
wire [47:0] rot_q1, rot_q2;         // {odd line, even line}

pc10_fb_rotram rotram1
(
	.wrclock(clk_vid),
	.wraddress(px_addr1),
	.data(px_rgb1),
	.wren(px_en1),
	.rdclock(clk_mem),
	.rdaddress({pair1[0], cnt[7:0]}),
	.q(rot_q1)
);

pc10_fb_rotram rotram2
(
	.wrclock(clk_vid),
	.wraddress(px_addr2),
	.data(px_rgb2),
	.wren(px_en2),
	.rdclock(clk_mem),
	.rdaddress({pair2[0], cnt2[7:0]}),
	.q(rot_q2)
);

// Pack two pixels
function [63:0] rot_beat(input [47:0] q, input ccw);
	reg [23:0] l, r;
	begin
		l = ccw ? q[23:0]  : q[47:24];
		r = ccw ? q[47:24] : q[23:0];
		rot_beat = {8'd0, r[7:0], r[15:8], r[23:16], 8'd0, l[7:0], l[15:8], l[23:16]};
	end
endfunction

wire second1 = !screenswap;
wire second2 =  screenswap;

// Output column
wire [7:0] rot_last = vertical ? 8'd239 : 8'd119;
wire [7:0] rot_p1   = {1'b0, pair1} + ((vertical && second1) ? 8'd120 : 8'd0);
wire [7:0] rot_p2   = {1'b0, pair2} + ((vertical && second2) ? 8'd120 : 8'd0);
reg  [7:0] rot_col1, rot_col2;
always @(posedge clk_mem) begin
	rot_col1 <= rotate_ccw ? rot_p1 : rot_last - rot_p1;
	rot_col2 <= rotate_ccw ? rot_p2 : rot_last - rot_p2;
end

// Output line
wire [8:0] rot_row1 = {horizontal && (second1 ^ rotate_ccw), cnt[7:0]  ^ {8{rotate_ccw}}};
wire [8:0] rot_row2 = {horizontal && (second2 ^ rotate_ccw), cnt2[7:0] ^ {8{rotate_ccw}}};

wire [63:0] beat_data1 = rot ? rot_beat(rot_q1, rotate_ccw) : fb_data1;
wire [63:0] beat_data2 = rot ? rot_beat(rot_q2, rotate_ccw) : fb_data2;

wire [8:0] beat_last = rot ? 9'd255 : 9'd95;

// DDR write-out
reg [27:0] line_base, line_base2;
reg        act_m, act_m2, vbl_m, vbl_m2;
reg        fb_req, fb_req2;
wire       fb_ready, fb_ready2;

wire [27:0] beat_addr  = rot ? {8'd0, rot_row1, rot_col1, 3'b000} : line_base  + {16'd0, cnt,  3'b000};
wire [27:0] beat_addr2 = rot ? {8'd0, rot_row2, rot_col2, 3'b000} : line_base2 + {16'd0, cnt2, 3'b000};

localparam B_IDLE = 2'd0, B_SETTLE = 2'd1, B_REQ = 2'd2, B_HOLD = 2'd3;
reg [1:0] st1, st2;
reg       sc1, sc2;              // settle countdown
reg       ddr_turn;              // 0 = ch1 may request, 1 = ch2
reg       restart1, restart2;    // line ended; reload cnt once the current beat retires
reg [8:0] lines1, lines2;        // lines sent this frame, capped at 240
reg [1:0] s1_missing;            // screen-2 frames started since screen 1 last started one

// Buffer management: three buffers, so the one on HDMI is never written
// (no tearing). wbuf = being written, rbuf = last finished (fresh = not shown
// yet), dbuf = on HDMI (FB_BASE). A finished frame swaps wbuf / rbuf; at the
// start of the HDMI vblank a fresh rbuf swaps with dbuf.
reg       fresh;
reg [2:0] fbvbl_s;               // FB_VBL brought into clk_mem
reg       frame_done;            // a complete frame is in wbuf
reg [1:0] nw, nr, nd;            // next-state scratch
reg       nf;

always @(posedge clk_mem) begin
	act_m  <= vid_active1;
	act_m2 <= vid_active2;
	vbl_m  <= vbl1;
	vbl_m2 <= vbl2;

	// line framing: flag a restart; cnt reloads at the next IDLE
	if (!vid_active1 && act_m ) restart1 <= 1'b1;
	if (!vid_active2 && act_m2) restart2 <= 1'b1;

	// channel 1
	case (st1)
		B_IDLE: begin
			if (restart1) begin
				restart1 <= 1'b0;
				// At most 240 lines a frame (a PPU reset restarts the line count)
				if (lines1 != 9'd240) begin
					//cnt    <= 8'd0;
					if (!rot || lines1[0]) cnt <= 9'd0;
					pair1  <= lines1[7:1];
					lines1 <= lines1 + 9'd1;
				end
			//end else if (cnt != 8'd96) begin
			end else if (!cnt[8]) begin
				st1 <= B_SETTLE;
				sc1 <= 1'b1;
			end else if (!ddr_turn) begin
				ddr_turn <= 1'b1;          // idle: hand the port to ch2
			end
		end
		B_SETTLE: begin
			if (sc1) sc1 <= 1'b0;
			else if (!ddr_turn) begin
				fb_req <= 1'b1;
				st1    <= B_REQ;
			end
		end
		B_REQ: if (fb_ready) begin
			fb_req <= 1'b0;
			st1    <= B_HOLD;
		end
		B_HOLD: if (!DDRAM_BUSY) begin
			//cnt <= cnt + 8'd1;
			//if (cnt == 8'd95) line_base <= line_base + line_step;
			cnt <= (cnt == beat_last) ? 9'd256 : cnt + 9'd1;
			if (cnt == beat_last) line_base <= line_base + line_step;
			ddr_turn <= 1'b1;
			st1      <= B_IDLE;
		end
	endcase

	// channel 2
	case (st2)
		B_IDLE: begin
			if (restart2) begin
				restart2 <= 1'b0;
				if (lines2 != 9'd240) begin
					//cnt2   <= 8'd0;
					if (!rot || lines2[0]) cnt2 <= 9'd0;
					pair2  <= lines2[7:1];
					lines2 <= lines2 + 9'd1;
				end
			//end else if (cnt2 != 8'd96) begin
			end else if (!cnt2[8]) begin
				st2 <= B_SETTLE;
				sc2 <= 1'b1;
			end else if (ddr_turn) begin
				ddr_turn <= 1'b0;
			end
		end
		B_SETTLE: begin
			if (sc2) sc2 <= 1'b0;
			else if (ddr_turn) begin
				fb_req2 <= 1'b1;
				st2     <= B_REQ;
			end
		end
		B_REQ: if (fb_ready2) begin
			fb_req2 <= 1'b0;
			st2     <= B_HOLD;
		end
		B_HOLD: if (!DDRAM_BUSY) begin
			//cnt2 <= cnt2 + 8'd1;
			//if (cnt2 == 8'd95) line_base2 <= line_base2 + line_step;
			cnt2 <= (cnt2 == beat_last) ? 9'd256 : cnt2 + 9'd1;
			if (cnt2 == beat_last) line_base2 <= line_base2 + line_step;
			ddr_turn <= 1'b0;
			st2      <= B_IDLE;
		end
	endcase

	// frame framing (at each screen's vblank end) and reset; last so they win
	frame_done = 1'b0;

	if (!vbl2 && vbl_m2) begin
		cnt2       <= 9'd256;  line_base2 <= frame_base2;   lines2 <= 9'd0;
		st2 <= B_IDLE;  fb_req2 <= 1'b0;  restart2 <= 1'b0;
		// No NES frames while its PPU is in reset: after two PC10 frames the
		// PC10 screen takes over the buffer swap.
		if (s1_missing == 2'd2) frame_done = 1'b1;
		else                    s1_missing <= s1_missing + 2'd1;
	end

	if (!vbl1 && vbl_m) begin
		// NES frame done: swap buffers. Screen 2 carries on into the next one.
		frame_done = 1'b1;
		s1_missing <= 2'd0;
		cnt        <= 9'd256;  line_base <= frame_base1;   lines1 <= 9'd0;
		st1 <= B_IDLE;  fb_req <= 1'b0;  restart1 <= 1'b0;
	end

	// buffer management; blocking scratch so both swaps fit in one clock
	fbvbl_s <= {fbvbl_s[1:0], FB_VBL};
	nw = wbuf;  nr = rbuf;  nd = dbuf;  nf = fresh;
	if (frame_done) begin
		nw = rbuf;  nr = wbuf;  nf = 1'b1;
	end
	if (fbvbl_s[1] && !fbvbl_s[2] && nf) begin      // HDMI vblank starts
		nd = nr;  nr = dbuf;  nf = 1'b0;
	end
	wbuf <= nw;  rbuf <= nr;  dbuf <= nd;  fresh <= nf;

	if (reset) begin
		cnt        <= 9'd256;  line_base  <= 28'd0;
		cnt2       <= 9'd256;  line_base2 <= 28'd0;
		st1 <= B_IDLE;  fb_req  <= 1'b0;  restart1 <= 1'b0;
		st2 <= B_IDLE;  fb_req2 <= 1'b0;  restart2 <= 1'b0;
		ddr_turn <= 1'b0;
		wbuf     <= 2'd0;
		rbuf     <= 2'd1;
		dbuf     <= 2'd2;
		fresh    <= 1'b0;
		lines1   <= 9'd0;
		lines2   <= 9'd0;
		s1_missing <= 2'd0;
	end
end

// Border clear for Keep Aspect Ratio: on entering a keep-aspect layout, or a
// reset in one, zero only the bars in all three buffers, one beat at a time,
// through the lowest-priority DDR channel. It first waits for three PC10
// frame starts, so lines still drawn at the old layout's addresses can't
// land in a bar after it was cleared.

reg  [1:0] clr_lay;            // layout being cleared for: {side by side, stacked}
reg        clr_run;
reg        clr_redo;           // a reset came while a beat was in flight
reg  [1:0] clr_buf;
reg  [8:0] clr_line;           // 0-479
reg  [7:0] clr_beat;           // 0-191: 1536 bytes a line
reg [19:0] clr_lbase;          // clr_line * 1536
reg        clr_wait;           // request sent, waiting for ready
reg        clr_req;
reg        clr_arm;            // a clear is due: waiting for the writers to restart
reg  [1:0] clr_frames;         // PC10 frame starts still to wait for
reg        clr_vbm_d;
wire       clr_ready;

wire  [1:0] lay_now    = {kar_h, kar_v};
wire        clr_inside = clr_lay[1] ? (clr_line >= 9'd120 && clr_line < 9'd360)
                                    : (clr_beat >= 8'd48  && clr_beat < 8'd144);
wire [19:0] clr_off    = clr_lbase + {9'd0, clr_beat, 3'b000};
wire        clr_step   = clr_run && (clr_wait ? clr_ready : clr_inside);

always @(posedge clk_mem) begin
	clr_req   <= 1'b0;
	clr_vbm_d <= vbl_m2;
	if (reset) clr_redo <= 1'b1;

	if ((reset || clr_redo || lay_now != clr_lay) && !clr_wait) begin
		clr_redo   <= 1'b0;
		clr_lay    <= lay_now;
		//clr_run   <= |lay_now;
		clr_run    <= 1'b0;
		clr_arm    <= |lay_now;
		clr_frames <= 2'd3;
		clr_buf    <= 2'd0;
		clr_line   <= 9'd0;
		clr_beat   <= 8'd0;
		clr_lbase  <= 20'd0;
	end else if (clr_arm) begin
		if (clr_vbm_d && !vbl_m2) begin          // a PC10 frame starts
			if (clr_frames == 2'd1) begin
				clr_arm <= 1'b0;
				clr_run <= 1'b1;
			end
			clr_frames <= clr_frames - 2'd1;
		end
	end else if (clr_run) begin
		if (!clr_wait && !clr_inside) begin
			clr_req  <= 1'b1;
			clr_wait <= 1'b1;
		end
		if (clr_wait && clr_ready) clr_wait <= 1'b0;

		if (clr_step) begin
			if (clr_beat == 8'd191) begin
				clr_beat <= 8'd0;
				if (clr_line == 9'd479) begin
					clr_line  <= 9'd0;
					clr_lbase <= 20'd0;
					if (clr_buf == 2'd2) clr_run <= 1'b0;
					else                 clr_buf <= clr_buf + 2'd1;
				end else begin
					clr_line  <= clr_line + 9'd1;
					clr_lbase <= clr_lbase + 20'd1536;
				end
			end else begin
				clr_beat <= clr_beat + 8'd1;
			end
		end
	end
end

assign DDRAM_CLK = clk_mem;

ddram ddram
(
	.DDRAM_CLK(clk_mem),
	.DDRAM_BUSY(DDRAM_BUSY),
	.DDRAM_BURSTCNT(DDRAM_BURSTCNT),
	.DDRAM_ADDR(DDRAM_ADDR),
	.DDRAM_DOUT(DDRAM_DOUT),
	.DDRAM_DOUT_READY(DDRAM_DOUT_READY),
	.DDRAM_RD(DDRAM_RD),
	.DDRAM_DIN(DDRAM_DIN),
	.DDRAM_BE(DDRAM_BE),
	.DDRAM_WE(DDRAM_WE),

	.ch1_addr({beat_addr[27:22], wbuf, beat_addr[19:0]}),
	.ch1_dout(),
	//.ch1_din(fb_data1),
	.ch1_din(beat_data1),
	.ch1_req(fb_req),
	.ch1_rnw(1'b0),
	.ch1_ready(fb_ready),

	.ch2_addr({beat_addr2[27:22], wbuf, beat_addr2[19:0]}),
	.ch2_dout(),
	//.ch2_din(fb_data2),
	.ch2_din(beat_data2),
	.ch2_req(fb_req2),
	.ch2_rnw(1'b0),
	//.ch2_ready(fb_ready2)
	.ch2_ready(fb_ready2),

	.ch3_addr({6'd0, clr_buf, clr_off}),   // border clear
	.ch3_din(64'd0),
	.ch3_req(clr_req),
	.ch3_ready(clr_ready)
);

endmodule

// One screen's line capture: each pixel (ce_pix rising edge; 4 clk per pixel)
// is written as 3 bytes into a 768-byte line RAM.
module pc10_fb_capture
(
	input         clk,
	input         reset,
	input  [23:0] rgb,
	input         ce_pix,       // level or pulse; the rising edge is the pixel strobe
	input         active,       // !hblank && !vblank
	input         vblank,
	input         div_cols,     // blank the first two columns
	input         div_lines,    // blank the first two lines

	output  [9:0] wr_addr,
	output  [7:0] wr_data,
	output        wr_en,

	output  [9:0] px_addr,      // {line pair parity, pixel, odd line}
	output [23:0] px_rgb,
	output        px_en
);

reg old_active, old_ce;
always @(posedge clk) begin
	old_active <= active;
	old_ce     <= ce_pix;
end

wire line_start = active && !old_active;    // once per captured line
wire pix_stb    = ce_pix && !old_ce;        // every pixel, blanking included

reg [23:0] rgb_hold, RGBcap;
reg  [1:0] bytecnt;     // 0..2 = writing that byte, 3 = idle
reg  [8:0] pix_num;     // pixel strobes seen since line start
reg  [7:0] dest_idx;    // destination pixel = pix_num - 1
reg        cap_run, pix_arm;
reg  [8:0] linecnt;

// dest_idx * 3, without a multiplier
assign wr_addr = {1'b0, dest_idx, 1'b0} + {2'b0, dest_idx} + {8'd0, bytecnt};
assign wr_en   = (bytecnt != 2'd3);
assign wr_data = (bytecnt == 2'd0) ? RGBcap[23:16] : (bytecnt == 2'd1) ? RGBcap[15:8] : RGBcap[7:0];

wire [1:0] line0 = linecnt[1:0] - 2'd1;
assign px_addr = {line0[1], dest_idx, line0[0]};
assign px_rgb  = RGBcap;
assign px_en   = (bytecnt == 2'd0);

always @(posedge clk) begin
	pix_arm <= 1'b0;
	if (bytecnt != 2'd3) bytecnt <= bytecnt + 2'd1;

	if (pix_stb) rgb_hold <= rgb;

	if (pix_arm) begin
		RGBcap  <= rgb_hold;
		bytecnt <= 2'd0;
		if (div_cols  && dest_idx < 8'd2) RGBcap <= 24'h0;                          //black pixels for horz divider
		if (div_lines && (linecnt == 9'd1 || linecnt == 9'd2)) RGBcap <= 24'h0;     //black pixels for vert divider
	end

	if (cap_run && pix_stb) begin
		pix_num  <= pix_num + 1'b1;
		dest_idx <= pix_num[7:0];
		pix_arm  <= 1'b1;
		if (pix_num == 9'd255) cap_run <= 1'b0;   // strobe 256 wrote destination 255
	end

	// A strobe on the line-start clock is destination 0 (this overrides the above)
	if (line_start) begin
		cap_run <= 1'b1;
		bytecnt <= 2'd3;
		linecnt <= linecnt + 1'b1;
		if (pix_stb) begin
			pix_num  <= 9'd1;
			dest_idx <= 8'd0;
			pix_arm  <= 1'b1;
		end else begin
			pix_num  <= 9'd0;
			pix_arm  <= 1'b0;
		end
	end

	if (vblank) linecnt <= 9'd0;

	if (reset) begin
		cap_run <= 1'b0;
		bytecnt <= 2'd3;
		pix_num <= 9'd0;
		linecnt <= 9'd0;
	end
end

endmodule


// Rotation line RAM
module pc10_fb_rotram
(
	input             wrclock,
	input       [9:0] wraddress,    // {pair, pixel, odd line}
	input      [23:0] data,
	input             wren,
	input             rdclock,
	input       [8:0] rdaddress,    // {pair, pixel}
	output reg [47:0] q             // {odd line, even line}
);

(* ramstyle = "M10K, no_rw_check" *) reg [23:0] even_ram [0:511];
(* ramstyle = "M10K, no_rw_check" *) reg [23:0] odd_ram  [0:511];
reg [23:0] q_even, q_odd;

always @(posedge wrclock) if (wren && !wraddress[0]) even_ram[wraddress[9:1]] <= data;
always @(posedge wrclock) if (wren &&  wraddress[0]) odd_ram[wraddress[9:1]]  <= data;

always @(posedge rdclock) begin
	q_even <= even_ram[rdaddress];
	q_odd  <= odd_ram[rdaddress];
	q      <= {q_odd, q_even};
end

endmodule
