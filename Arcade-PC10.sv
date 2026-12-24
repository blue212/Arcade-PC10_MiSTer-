//============================================================================
//
// PC10 NES Arcade for MiSTer FPGA
// Copyright (c) 2025 Blue212
//
//  This program is free software; you can redistribute it and/or modify it
//  under the terms of the GNU General Public License as published by the Free
//  Software Foundation; either version 2 of the License, or (at your option)
//  any later version.
//
//  This program is distributed in the hope that it will be useful, but WITHOUT
//  ANY WARRANTY; without even the implied warranty of MERCHANTABILITY or
//  FITNESS FOR A PARTICULAR PURPOSE.  See the GNU General Public License for
//  more details.
//
//  You should have received a copy of the GNU General Public License along
//  with this program; if not, write to the Free Software Foundation, Inc.,
//  51 Franklin Street, Fifth Floor, Boston, MA 02110-1301 USA.
//
//============================================================================

module emu
(
	`include "sys/emu_ports.vh"
);

///////// Default values for ports not used in this core /////////

assign ADC_BUS  = 'Z;
assign {UART_RTS, UART_TXD, UART_DTR} = 0;
assign {SD_SCK, SD_MOSI, SD_CS} = 'Z;
//assign {SDRAM_DQ, SDRAM_A, SDRAM_BA, SDRAM_CLK, SDRAM_CKE, SDRAM_DQML, SDRAM_DQMH, SDRAM_nWE, SDRAM_nCAS, SDRAM_nRAS, SDRAM_nCS} = 'Z;
//assign {DDRAM_CLK, DDRAM_BURSTCNT, DDRAM_ADDR, DDRAM_DIN, DDRAM_BE, DDRAM_RD, DDRAM_WE} = '0;  

//assign VGA_SL = 0;
assign VGA_F1 = 0;
assign VGA_SCALER  = 0;
assign VGA_DISABLE = 0;
assign HDMI_FREEZE = 0;
assign HDMI_BLACKOUT = 0;
assign HDMI_BOB_DEINT = 0;

wire  [3:0] cartSel;   // Z80 CSEL: cartridge slot 0-9

assign AUDIO_S = 1;          // signed: DC blocked, 0 = quiet (audio_dc, below)
assign AUDIO_L = audio_dc;
assign AUDIO_R = audio_dc;

assign AUDIO_MIX = 0;

assign LED_DISK  = {1'b1, SPECIALn};    // yellow: 2A03E pin 30 high - game halted by the Z80 (time up)
assign LED_POWER = {1'b1, ~gameRESn};   // red:    /GAME RES low - Z80 is holding the 2A03 in reset
assign BUTTONS = 0;

//////////////////////////////////////////////////////////////////

wire [1:0] ar = status[122:121];

assign VIDEO_ARX = rot_kar ? 13'd3 :
                   fs_kar  ? (horizontal ? 13'd8 : 13'd2) :
                   (!ar)   ? (fb_rotate ? 13'd3 : 13'd4) : {11'd0, ar - 2'd1};
assign VIDEO_ARY = rot_kar ? (horizontal ? 13'd8 : 13'd2) :
                   fs_kar  ? 13'd3 :
                   (!ar)   ? (fb_rotate ? 13'd4 : 13'd3) : 13'd0;

`include "build_id.v" 
localparam CONF_STR = {
	"A.PC10;;",
	"-;",
	"O[10],SNAC,Off,On;",
	"O[13],Swap Joysticks,No,Yes;",
	"-;",
	"O[122:121],Aspect ratio,Original,Full Screen,[ARC1],[ARC2];",
	//"O[2],TV Mode,NTSC,PAL;",	
	//"O[5:3],Scandoubler Fx,None,HQ2x,CRT 25%,CRT 50%,CRT 75%;",	
	"O[6],Palette Overide,No,Yes;",	
	"h0O[9:7],Palette,2C02,2C03,2C05-99,PC10Better,Kitrinx,Smooth,Wavebeam,SonyCXA;",
	"h1O[12],Swap Screen,No,Yes;",
	"h1O[17:16],Split Screen,Vert,Horz,No;",	
	//"h2O[11],Divider,No,Yes;",	
	"h2O[44],Keep Aspect Ratio,Yes,No;",
	"h2O[47:46],Rotate,No,CW,CCW;",        // split screen only	
	"-;",	
	"O[25],BIOStype,single,dual;",	
	"H3O[45],Cabinet type,4 Buttons,5 Buttons;",   // countertop control panel, single BIOS only
	"H3O[30],Timer,On,Off;",   // countertop LED board time overlay; single BIOS only
	"P1,DIPS;",
	"P1O[35:31],Time per Coin,3:00,3:10,3:20,3:30,3:40,3:50,4:00,4:10,4:20,4:30,4:40,4:50,2:00,2:10,2:20,2:30,2:40,2:50;",
	"P1O[37:36],Prime Time,2 Coins,4 Coins,Off;",
	"P1O[41:38],Prime Bonus,25%,33%,42%,50%,58%,67%,75%,83%,92%,100%,8%,17%;",
	"P1O[42],Free Play,No,Yes;",
	"P1O[43],Attract Music,On,Off;",
	"P1O[21],Service,No,Yes;",
	"-;",
	//"DIP;",	
	//"-;",	 
	"T[0],Reset;",
	"R[0],Reset and close OSD;",
	"J1,A,B,Select,Start,Enter,Coin,Channel,Reset;",
	"jn,A,B,Select,Start,X,L,Y,R;",// name mapping: Enter = X, Coin = L, Channel = Y, Reset = R
	"jp,B,Y,Select,Start,A,X,R;",// positional mapping
	"v,0;", // [optional] config version 0-99. 
	        // If CONF_STR options are changed in incompatible way, then change version number too,
			  // so all options will get default values on first start.
	"V,v",`BUILD_DATE 
};

wire forced_scandoubler;
wire   [1:0] buttons;
wire [127:0] status;
wire  [10:0] ps2_key;

wire [23:0] joyA,joyB,joyC,joyD;

hps_io #(.CONF_STR(CONF_STR)) hps_io
(
	.clk_sys(clk_sys),
	.HPS_BUS(HPS_BUS),
	.EXT_BUS(),
	.gamma_bus(),
	
	.ioctl_download(ioctl_download),
	.ioctl_addr(ioctl_addr),
	.ioctl_wr(ioctl_wr),
	.ioctl_dout(ioctl_dout),
	.ioctl_wait(ioctl_wait),
	.ioctl_index(ioctl_index),

	.forced_scandoubler(forced_scandoubler),
	
	.joystick_0(joyA),
	.joystick_1(joyB),
	.joystick_2(joyC),
	.joystick_3(joyD),

	.buttons(buttons),
	.status(status),
	.status_menumask({dual,divide_status,dual,status[6]}),	
	
	.ps2_key(ps2_key)
);

wire         ioctl_download;
wire [24:0]  ioctl_addr;
wire         ioctl_wait;
wire         ioctl_wr; 
wire [15:0]  ioctl_index;  
wire [7:0]   ioctl_dout;

///////////////////////   CLOCKS   ///////////////////////////////

wire clk_sys;
wire clk_mem;
wire locked;
pll pll
(
	.refclk(CLK_50M),
	.rst(0),
	.outclk_0(clk_mem),
	.outclk_1(clk_sys),
	.locked(locked)
);

// Changing BIOStype in the OSD resets the whole system
reg  [1:0] bios_old;   // {Cabinet type, BIOStype}
reg [15:0] bios_rst = 16'd0;
always @(posedge clk_sys) begin
	bios_old <= {status[45], status[25]};
	if (bios_old != {status[45], status[25]})  bios_rst <= 16'hFFFF;
	else if (bios_rst != 16'd0) bios_rst <= bios_rst - 16'd1;
end

wire reset = RESET | status[0] | buttons[1] | dltimer == 4'd1 | (bios_rst != 16'd0);

reg  [26:0] act_cnt;
always @(posedge clk_sys) act_cnt <= act_cnt + 1'd1; 
assign LED_USER    = act_cnt[26]  ? act_cnt[25:18]  > act_cnt[7:0]  : act_cnt[25:18]  <= act_cnt[7:0];

reg old_ioctl_download;
reg downloading = 1'b1;
reg [3:0] dltimer = 4'd15;

always @(posedge clk_sys) begin
	if(old_ioctl_download && !ioctl_download) begin //falling edge of
	  downloading <= 1'b0;
	end
  old_ioctl_download <= ioctl_download;
  
  	if(!downloading && dltimer > 4'd0) begin
	  dltimer <= dltimer - 1'b1;
	end
  
end

//////////////////////////////////////////////////////////////////
// Video and Audio
wire [23:0] video_output,video_output2;// 24-bit RGB
wire [15:0] audio_output,audio_output2;  

wire        disp_on = dual ? displayMASKn : 1'b1;   // 1 = show the game picture (dual board)
wire        ctrl_on = cntrlMASKn;                   // 1 = Start / Select reach the game
wire [7:0] R1 = disp_on ? video_output[23:16] : 8'd0;
wire [7:0] G1 = disp_on ? video_output[15:8]  : 8'd0;
wire [7:0] B1 = disp_on ? video_output[7:0]   : 8'd0;


wire [7:0] R2 = {~R[3:0],4'd0};
wire [7:0] G2 = {~G[3:0],4'd0};
wire [7:0] B2 = {~B[3:0],4'd0};

wire hblank,hblank2;
wire hsync,hsync2;
wire vblank,vblank2;
wire vblank2_240;     // PC10 screen as a 240-line picture (PCside VBlank240)
wire vsync,vsync2;
wire ce_pix,ce_pix2;

wire [21:0] gamma_bus;

wire show_pc = dual ? ~screenswap : (~gameInstn ^ screenswap);

wire [4:0] pck_t   = status[35:31];                                   // 0 = 3:00 .. 11 = 4:50, 12 = 2:00 .. 17 = 2:50
wire [4:0] pck_ts  = (pck_t < 5'd12) ? pck_t + 5'd6 : pck_t - 5'd12;  // 10 s steps above 2:00
wire [1:0] pck_pm  = status[37:36];                                   // 0 = Prime 2 coins, 1 = Prime 4 coins, 2 = off
wire       pck_prime = ~pck_pm[1];
wire [4:0] pck_tsl = (pck_prime && pck_ts > 5'd12) ? 5'd12 : pck_ts;  // Prime Time settings stop at 4:00
wire [5:0] pck_tcode = 6'h1C + {pck_tsl, 1'b0};
wire [7:0] pck_sw2 = status[42] ? 8'h80 :
                     {(pck_pm == 2'd0) ? 2'b10 : (pck_pm == 2'd1) ? 2'b00 : 2'b11, pck_tcode};
wire [3:0] pck_b   = status[41:38];                                   // 0 = 25 % .. 9 = 100 %, 10 = 8 %, 11 = 17 %
wire [4:0] pck_n   = (pck_b < 4'd10) ? {1'b0, pck_b} + 5'd3 : {1'b0, pck_b} - 5'd9;   // bonus step 1..12
wire [4:0] pck_c   = pck_n + ((pck_pm == 2'd0) ? 5'd6 : 5'd3);
wire [5:0] pck_bcd = (pck_c >= 5'd10) ? {2'b01, pck_c[3:0] - 4'd10} : {2'b00, pck_c[3:0]};
wire [7:0] pck_sw1 = {status[21], ~status[43], pck_prime ? pck_bcd : 6'd0};

wire       vblank_c = vblank;

wire [15:0] ledDigits;
wire        timer_on = ~status[30];
wire [23:0] ov_rgb;

led_overlay led_overlay (
	.clk(clk_sys),
	.ce_pix(show_pc ? ce_pix2 : ce_pix),
	.hblank(show_pc ? hblank2 : hblank),
	.vblank(show_pc ? vblank2_240 : vblank_c),
	.enable(timer_on & ~dual),   // single BIOS only
	.digits(ledDigits),
	.y0(9'd14),                    // both 240-line pictures: 30 (PC10) / 31 (NES) lines after vsync on a CRT
	.rgb_in((dual | displayMASKn) ? (show_pc ? (vblank2 ? 24'd0 : {R2,G2,B2}) : {R1,G1,B1}) : 24'd0),   // countertop: /DISP MASK blanks the monitor; PC10 border lines black
	.rgb_out(ov_rgb)
);

arcade_video#(256,24,0) arcade_video
(
	.*,
	
	.clk_video(clk_sys),
	.ce_pix(show_pc ? ce_pix2 : ce_pix),
	
	.RGB_in(ov_rgb),
	.HBlank(show_pc ? hblank2 : hblank),
	.VBlank(show_pc ? vblank2_240 : vblank_c),   // both pictures 240 lines
	.HSync(show_pc ? hsync2 : hsync),
	.VSync(show_pc ? vsync2 : vsync),
	.fx(status[5:3]),
	.forced_scandoubler(1'b0)
	//.gamma_bus(gamma_bus)
	
);

// Zapper
reg Sensor;
reg Trigger;

//////////////////////////////////////////////////////////////////
// NES System 1
nes_system nes1 (
	.Clk(clk_sys),
	.Clk4x(clk_mem),	 
	.Reset(reset),
	.VideoOut(video_output),
	.AudioOut(audio_output),
	
	.VBlank(vblank),
	.HBlank(hblank),
	.VSync(vsync),
	.HSync(hsync),
	.PCLK(ce_pix),
	
	.PALETTE(PALETTE),
	.PPUtype(PPUtype),
	.Mapper(Mapper),
	.Mirroring(Mirroring),	
	
	.romreadCHR(romreadCHR1),
	.romreadPRG(romreadPRG1),
	.PPU_nRD(PPU_nRD1),
	.PPU_CHR_rd(PPU_CHR_rd1),   // CHR ROM read strobe (from ALE falling)
	.CPU_nRD(CPU_nRD1),
	.CPUAddr(CPUAddr1),
	.PPUAddr(PPUAddr1),	 
	
	.OUT(OUT),
	.nIN(nIN),
	.controller1_data(joypad1_data | controller1_data),
	.controller2_data(joypad2_data | controller2_data), 
	.zapper_sensor(Sensor),
	.zapper_trigger(Trigger & ctrl_on),
   .nNMI(nNMI),

	// PlayChoice-10 supervisor lines into the 2A03E (sheet 6)
	.cpuReset(~gameRESn),   // pin 3  /RST = /GAME RES : Z80 holds only the 2A03 in reset
	.cpuHalt(SPECIALn),     // pin 30      = /SPECIAL  : high halts the 2A03 (time up)
	.ppuReset(~ppuRES)      // 2C03 RST    = /PPU RES  : Z80 resets the PPU before each game start
);

wire [7:0] R,G,B;

wire biostype = status[25];// OSD default (0) = single; 1 = dual

wire HBlank1;
wire VBlank1;
wire HSync1;
wire VSync1;
wire ce_pix1;

//temp
assign hblank2 = HBlank1;
assign vblank2 = VBlank1;
assign ce_pix2 = ce_pix1;
assign hsync2 = HSync1;
assign vsync2 = VSync1;

wire gameRESn;
wire ppuRES;
wire SPECIALn;
wire gameSTOPn;
wire soundMASKn;
wire pc_enter;
wire pc_coin1;
wire pc_service;
wire pc_channel;
wire pc_reset;
// APU audio: DC blocker, then /SOUND MASK (rtl/pc10_audio_dc.v): no pop when the
// Z80 switches the game sound on or off at a screen change.
wire [15:0] audio_dc;

wire               adc_hold = 1'b0;   // core frozen (savestate): keep the output, then reseed
wire               adc_mute = ~soundMASKn;   // 1 = silent (/SOUND MASK low)
reg          [3:0] adc_div;
reg         [15:0] adc_xp;
reg  signed [39:0] adc_y;
reg                adc_seed = 1'b1;
reg         [15:0] adc_dout;            // signed

wire signed [16:0] adc_dx  = $signed({1'b0, audio_output}) - $signed({1'b0, adc_xp});
wire signed [39:0] adc_y_n = adc_y + ($signed({{23{adc_dx[16]}}, adc_dx}) <<< 16) - (adc_y >>> 15);
wire signed [23:0] adc_yi  = adc_y_n[39:16];
wire        [15:0] adc_ysat = (adc_yi >  24'sd32767) ? 16'h7FFF :
                              (adc_yi < -24'sd32768) ? 16'h8000 : adc_yi[15:0];

always @(posedge clk_sys) begin
	if (reset || adc_hold) adc_seed <= 1'b1;
	if (!adc_hold) begin
		adc_div <= (adc_div == 4'd11) ? 4'd0 : adc_div + 4'd1;
		if (adc_div == 4'd0) begin
			adc_xp <= audio_output;
			if (adc_seed) adc_seed <= 1'b0;          // first sample after a hold / reset: no step
			else          adc_y    <= adc_y_n;
			adc_dout <= adc_mute ? 16'd0 : (adc_seed ? adc_y[31:16] : adc_ysat);
		end
	end
end
assign audio_dc = adc_dout;

wire cntrlMASKn;
wire displayMASKn;
wire gameInstn;
wire nNMI;

//
PCside u_PCside (
    .clk_sys        (clk_sys),
    .reset          (reset),
    
    .HBlank         (HBlank1),
    .VBlank         (VBlank1),
    .VBlank240      (vblank2_240),
    .HSync          (HSync1),
    .VSync          (VSync1),
    .ce_pix         (ce_pix1),
    
    .R1             (R),
    .G1             (G),
    .B1             (B),
    
    .ioctl_wr       (ioctl_wr),
    .ioctl_addr     (ioctl_addr),
    .ioctl_dout     (ioctl_dout),
    .ioctl_download (ioctl_download),
    .ioctl_index    (ioctl_index),
    
    .cabinet        (status[45]),   // countertop Cabinet type: 0 = 4 Buttons, 1 = 5 Buttons (single BIOS only)
    .biostype       (biostype),	 
    
    .joyA           (joyA),
    .btnEnter       (pc_enter),
    .btnCoin1       (pc_coin1),
    .btnService     (pc_service),
    .btnChannel     (pc_channel),
    .btnReset       (pc_reset),
    .gameRESn       (gameRESn),
    .ppuRES         (ppuRES),
    .SPECIALn       (SPECIALn),
    .gameSTOPn      (gameSTOPn),
    .soundMASKn     (soundMASKn),
    .cntrlMASKn     (cntrlMASKn),
    .displayMASKn   (displayMASKn),
    .gameInstn      (gameInstn),
    .cartSel        (cartSel),
    .slotsLoaded    (slots_loaded),
    .ledDigits      (ledDigits),
    .pckSW1         (pck_sw1),
    .pckSW2         (pck_sw2),
    .nNMI           (nNMI)
	 
);

 
////////////////////////////////////////////////////////////////// 
//palette  
wire palOveride = status[6];
//wire [2:0] PALETTE  = palOveride ? {1'b0,status[9:7]} : 4'd1;//Palette;
wire [3:0] PALETTE  = palOveride ? {1'b0,status[9:7]} : 4'd1;//defaults to 1(2c03);
//0	2C02
//1	2C03
//2	2C05-99
//3	PC10Better
//4	Kitrinx
//5	Smooth
//6	Wavebeam
//7	SonyCXA

//mapper
//0 Standard board + gun games
//1 A-Board - CNROM?
//2 B-Board - UNROM
//3 C-Board - mapper 87? goonies
//4 D-Board - MMC1 sg/SNROM?
//5 E-Board - MMC2 
//6 F-Board - MMC1 SLROM?
//7 G-Board - MMC3
//8 4 screen mirror
//9 H-Board - tqrom?
//A I-Board - mapper 7 AMROM?
//B K-Board - open golf

wire [3:0] PPUtype = 4'd1;

reg  [7:0] slot_cfg [0:9];
wire [7:0] cur_cfg   = (cartSel < 4'd10) ? slot_cfg[cartSel] : 8'h00;
wire [3:0] Mapper    = cur_cfg[7:4];
wire       Mirroring = cur_cfg[3];

reg  [9:0] slots_loaded = 10'd0;
reg        inst_dl_old;
always @(posedge clk_sys) begin
	inst_dl_old <= ioctl_download && ioctl_index == 2;
	if (ioctl_download && ioctl_index == 2 && !inst_dl_old) slots_loaded <= 10'd0;
	else if (ioctl_wr && ioctl_index == 2 && ioctl_addr < 25'h14000) slots_loaded[ioctl_addr[16:13]] <= 1'b1;
end

always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index == 4 && ioctl_addr < 25'd10) slot_cfg[ioctl_addr[3:0]] <= ioctl_dout;
end

wire joyswap = status[13];
wire snac = status[10];
wire dual = biostype;          // two screens whenever the dual BIOS is selected
wire vertical = status[17:16] == 2'd0;     // stacked (default): PC10 on top, NES below
wire horizontal = status[17:16] == 2'd1;   // side by side
                                           // 2 = no split: one screen on HDMI, the other on the analog output
wire screenswap = status[12] & dual;   // Swap Screen is shown and used with the dual BIOS only
wire divider = 1'b0;   // OSD Divider removed //status[11];
wire divide_status = dual && (vertical | horizontal);
wire keepAR = ~status[44] & divide_status;  // Keep Aspect Ratio (default Yes), split layouts only
wire fs_kar = keepAR & (ar == 2'd1) & horizontal;   // ... with Full Screen, side by side: real 8:3 shape, no letterbox (stacked keeps the letterbox)
wire fb_rotate     = divide_status & (status[47:46] == 2'd1 || status[47:46] == 2'd2);   // Rotate, split layouts only
wire fb_rotate_ccw = status[47];
wire rot_kar = fb_rotate & keepAR & ~ar[1];         // rotated with Original / Full Screen: real shape

//////////////////////////////////////////////////////////////////
//controller section

//Keyboard
reg btn_up,btn_down,btn_left,btn_right,btn_a,btn_b;
reg btn_select;                              // NES Game Select (player 1)
reg btn_enter,btn_channel,btn_reset;         // PC10 panel: ENTER, CHANNEL SELECT, RESET
reg btn_coin1,btn_service;//,btn_coin2
reg btn_1p_start,btn_2p_start;

wire pressed = ps2_key[9];
wire [7:0] code = ps2_key[7:0];
always @(posedge clk_sys) begin
	reg old_state;
	old_state <= ps2_key[10];
	if(old_state != ps2_key[10]) begin
		case(code)
			'h16: btn_1p_start <= pressed; // 1
			'h1E: btn_2p_start <= pressed; // 2
			//'h26: btn_3p_start <= pressed; // 3
			//'h25: btn_4p_start <= pressed; // 4				
			'h2E: btn_coin1    <= pressed; // 5
			//'h36: btn_coin2    <= pressed; // 6
			//'h3d: btn_coin3    <= pressed; // 7
			//'h3E: btn_coin4    <= pressed; // 8				
			'h46: btn_service  <= pressed; // 9
			//'h45: btn_service2 <= pressed; // 0				
			'h75: btn_up       <= pressed; // up
			'h72: btn_down     <= pressed; // down
			'h6B: btn_left     <= pressed; // left
			'h74: btn_right    <= pressed; // right
			'h14: btn_a        <= pressed; // ctrl
			'h11: btn_b        <= pressed; // alt
			'h29: btn_select   <= pressed; // space: Game Select
			'h5A: btn_enter    <= pressed; // enter (both Enter keys): ENTER
			'h21: btn_channel  <= pressed; // C: CHANNEL SELECT
			'h2D: btn_reset    <= pressed; // R: RESET
		endcase
	end
end

// PC10 panel buttons into PCside: joystick 1 or keyboard, so either acts as
assign pc_enter   = joyA[8]  | btn_enter;      // ENTER
assign pc_coin1   = joyA[9]  | btn_coin1;      // COIN 1, key 5
assign pc_service = btn_service;               // SERVICE, key 9 (held at power-up: service menu)
assign pc_channel = joyA[10] | btn_channel;    // CHANNEL SELECT
assign pc_reset   = joyA[11] | btn_reset;      // RESET

reg controller1_data, controller2_data; 
reg [7:0] shift_reg1,shift_reg2;
wire [2:0] OUT;
wire [1:0] nIN; 
reg [1:0]oldnIN;
reg joypad1_data,joypad2_data;
 
//joy bits 11..0 - reset,channel,coin,enter,start,select,B,A,u,d,l,r
//A,B,select,start,u,d,l,r - order in shift register
 
//
always @(posedge clk_sys) begin
	if (OUT[0]) begin
		shift_reg1 <= joyswap  ? {(joyB[4]|btn_a),(joyB[5]|btn_b),((joyB[6]|btn_select) & ctrl_on),((joyB[7]|btn_1p_start) & ctrl_on),(joyB[3]|btn_up),(joyB[2]|btn_down),(joyB[1]|btn_left),(joyB[0]|btn_right)} :
										 {(joyA[4]|btn_a),(joyA[5]|btn_b),((joyA[6]|btn_select) & ctrl_on),((joyA[7]|btn_1p_start) & ctrl_on),(joyA[3]|btn_up),(joyA[2]|btn_down),(joyA[1]|btn_left),(joyA[0]|btn_right)};

		shift_reg2 <= joyswap  ? {joyA[4],joyA[5],(joyA[6] & ctrl_on),((joyA[7]|btn_2p_start) & ctrl_on),joyA[3],joyA[2],joyA[1],joyA[0]} :
										 {joyB[4],joyB[5],(joyB[6] & ctrl_on),((joyB[7]|btn_2p_start) & ctrl_on),joyB[3],joyB[2],joyB[1],joyB[0]};
	end 	
	if (oldnIN[0] && !nIN[0]) begin
		shift_reg1 <= {shift_reg1[6:0], 1'b1};
		controller1_data <= shift_reg1[7];
	end 
	if (oldnIN[1] && !nIN[1]) begin	
		shift_reg2 <= {shift_reg2[6:0], 1'b1};
		controller2_data <= shift_reg2[7];			
	end
	oldnIN <= nIN;		
end 

always_comb begin
	if (snac) begin
		USER_OUT[0]   = OUT[0];//Strobe
		USER_OUT[1]   = joyswap ? nIN[1] : nIN[0];//Clk p1
		USER_OUT[2]   = 1'b1;
		USER_OUT[3]   = joyswap ? nIN[0] : nIN[1];//Clk p2
		USER_OUT[6:4] = 3'b111;	 
		joypad1_data = joyswap ? ~USER_IN[6] : ~USER_IN[5];//P1D0		 
		joypad2_data =  joyswap ? ~USER_IN[5] : ~USER_IN[6];//P2D0
		//Sensor = USER_IN[2];//D3
		Sensor = ~USER_IN[2];//D3
		Trigger = ~USER_IN[4];//D4 
	end else begin  
		USER_OUT = '1;      
		joypad1_data = 1'b0;
		joypad2_data = 1'b0;
		Sensor = 1'b0;
		Trigger = 1'b0; 
	end
end

//////////////////////////////////////////////////////////////////
//sdram

wire [7:0] romreadPRG1;
wire [7:0] romreadCHR1;
wire PPU_nRD1;
wire PPU_CHR_rd1;
wire CPU_nRD1;
wire [17:0] CPUAddr1;
wire [17:0] PPUAddr1;

sdram sdram
(
	.*,
	.init(~locked),
	.clk(clk_mem),
	
	.ch0_addr(ioctl_download ? ioctl_addr : {2'b00, cartSel, 1'b0, CPUAddr1}),   // game n's PRG at n * 0x80000
	.ch0_rd(!CPU_nRD1),
	.ch0_wr(ioctl_wr && ioctl_index==1 ),
	.ch0_din(ioctl_dout),
	.ch0_dout(romreadPRG1),
	.ch0_busy(ioctl_wait),
	
	.ch1_addr({2'b00, cartSel, 1'b1, PPUAddr1}),
	.ch1_rd(PPU_CHR_rd1 & ~ioctl_download),
	.ch1_wr(1'b0),
	.ch1_din(8'd0),
	.ch1_dout(romreadCHR1),
	.ch1_busy(),
	
	.ch2_addr(0),//CPUAddr2 + 25'h40000),
	.ch2_rd(0),//!CPU_nRD2),	
	.ch2_wr(0),	
	.ch2_din(0),
	.ch2_dout(),//romreadPRG2),
	.ch2_busy(),	
	
	.ch3_addr(0),//PPUAddr2 + 25'h60000),
	.ch3_rd(0),//!PPU_nRD2),
	.ch3_wr(0),	
	.ch3_din(0),
	.ch3_dout(),//romreadCHR2),
	.ch3_busy(),
	
	.refresh(~gameRESn & ~ioctl_download)
);

//////////////////////////////////////////////////////////////////
//framebuffer
//
// Both screens in the MiSTer DDR framebuffer when the dual BIOS is selected.

pc10_fb pc10_fb
(
	.clk_vid(clk_sys),
	.clk_mem(clk_mem),
	.reset(reset),

	// screen 1: NES / game
	.rgb1({R1,G1,B1}),
	.ce_pix1(ce_pix),
	.hblank1(hblank),
	.vblank1(vblank),

	// screen 2: PC10 / Z80 menu
	.rgb2({R2,G2,B2}),
	.ce_pix2(ce_pix2),
	.hblank2(hblank2),
	.vblank2(vblank2),

	.vertical(vertical),
	.horizontal(horizontal),
	.screenswap(screenswap),
	.divider(divider),
	.keepAR(keepAR & ~fs_kar),   // letterbox with Original / ARC; Full Screen sends the plain split frame
	.rotate(fb_rotate),
	.rotate_ccw(fb_rotate_ccw),

	.FB_VBL(FB_VBL),
	.FB_BASE(FB_BASE),
	.FB_WIDTH(FB_WIDTH),
	.FB_HEIGHT(FB_HEIGHT),
	.FB_FORMAT(FB_FORMAT),
	.FB_STRIDE(FB_STRIDE),

	.DDRAM_CLK(DDRAM_CLK),
	.DDRAM_BUSY(DDRAM_BUSY),
	.DDRAM_BURSTCNT(DDRAM_BURSTCNT),
	.DDRAM_ADDR(DDRAM_ADDR),
	.DDRAM_DOUT(DDRAM_DOUT),
	.DDRAM_DOUT_READY(DDRAM_DOUT_READY),
	.DDRAM_RD(DDRAM_RD),
	.DDRAM_DIN(DDRAM_DIN),
	.DDRAM_BE(DDRAM_BE),
	.DDRAM_WE(DDRAM_WE)
);

//`ifdef MISTER_FB
assign FB_EN           = dual;
//assign FB_FORMAT       = 5'b00101;   // pc10_fb drives these two: they change with Rotate
//assign FB_STRIDE       = 0;
assign FB_FORCE_BLANK  = 0;
//`endif

endmodule
