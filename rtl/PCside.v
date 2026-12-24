
//PC10_z80side
//Copyright (c) 2026 Blue212


 module PCside (
    input clk_sys,
    input reset,
    output reg HBlank,
    output VBlank,
    output VBlank240,    // the screen as a 240-line picture: lines 8-247 (the 16 outside VBlank are blanked to black at the top level)
    output HSync,
    output VSync,
    output ce_pix,
	 
    output  [7:0] R1,
    output  [7:0] G1,
    output  [7:0] B1,

    input        ioctl_wr,
    input [24:0] ioctl_addr,
    input  [7:0] ioctl_dout,
    input        ioctl_download,
    input  [7:0] ioctl_index,
	 
    input cabinet,            //(single BIOS only): 0 = 4 Buttons, 1 = 5 Buttons    
    input biostype,	 

    input [24:0] joyA,

	 input btnEnter,           // ENTER
	 input btnCoin1,           // COIN 1
	 input btnService,         // SERVICE
	 input btnChannel,         // CHANNEL SELECT
	 input btnReset,           // RESET
	 output gameRESn,
	 output ppuRES,
	 output SPECIALn,
	 output gameSTOPn,
	 output soundMASKn,
	 output cntrlMASKn,     // 7D Q1 /CNTRL MASK: 0 = block Start / Game Select to the game
	 output displayMASKn,   // 7D Q2 /DISP MASK : 0 = blank the game monitor's RGB
	 output gameInstn,      // 7D Q6 GAME//INST (countertop): 1 = show the game, 0 = show the Z80 screen
	 output [3:0] cartSel,   // 7E Q6:3 CSEL: cartridge slot 0-9 the Z80 has selected
	 input  [9:0] slotsLoaded, // 1 = the MRA put a game in that slot
	 output [15:0] ledDigits,  // countertop LED board (PCK-01-LED): 4 BCD digits, MSD in [15:12]; 10-15 = blank
	 input  [7:0] pckSW1,      // SW1 {H, G, F, E, D, C, B, A}, 1 = ON (H = self-test, OSD Service)
	 input  [7:0] pckSW2,      // SW2 {P, O, N, M, L, K, J, I}, 1 = ON
	 input nNMI
);

assign ce_pix = ce_nes;

//*watchdog not implemented

reg  ce_nes;
reg  ce_cpu_p;
reg  ce_cpu_n;

// NES Clock Enable (Fixed /4)
// 21.47727 / 4 = 5.3693175 MHz
reg [1:0] nes_cnt;
always @(posedge clk_sys) begin
    if (reset) begin
        nes_cnt <= 2'd0;
        ce_nes  <= 1'b0;
    end else begin
        nes_cnt <= nes_cnt + 1'b1;
        ce_nes  <= (nes_cnt == 2'd3);
    end
end

//CPU Clock Enable (Fractional /5.369)
// Step = (4.0 / 21.477272) * 2^32 = 799909280
reg [31:0] cpu_acc;
reg        cpu_clk_last;

always @(posedge clk_sys) begin
    if (reset) begin
        cpu_acc      <= 32'd0;
        cpu_clk_last <= 1'b0;
        ce_cpu_p     <= 1'b0;
        ce_cpu_n     <= 1'b0;
    end else begin
        //cpu_acc <= cpu_acc + 32'd799860084;   // 3.99975 MHz
        cpu_acc <= cpu_acc + 32'd799909280;
        cpu_clk_last <= cpu_acc[31];        
        ce_cpu_p <= (cpu_acc[31] && !cpu_clk_last);// ce_cpu_p: Virtual 4MHz Rising Edge        
        ce_cpu_n <= (!cpu_acc[31] && cpu_clk_last);// ce_cpu_n: Virtual 4MHz Falling Edge
    end
end

//roms
//  ram8k rominstruct
//(
//	.address(ioctl_download ? (ioctl_addr) : cpu_A[12:0]),
//	.clock(clk_sys),
//	.data(ioctl_dout),
//	.wren(ioctl_wr && ioctl_index==2),
//	.q(romread1)
//);

// 10 games: one 8 KB instruction ROM per cartridge slot, game n at n * 0x2000
  ram80k rominstruct10
(
	.address(ioctl_download ? ioctl_addr[16:0] : {CSEL, cpu_A[12:0]}),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==2 && ioctl_addr < 25'h14000),
	.q(romread1)
);

wire [7:0] romread1;

  ram16k rombiossingle
(
	.address(ioctl_download ? (ioctl_addr) : cpu_A[13:0]),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr < 25'h4000) ),
	.q(cpu_Datain1)
);

  ram16k rombiosdual
(
	.address(ioctl_download ? (ioctl_addr) : cpu_A[13:0]),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'h4000 && ioctl_addr < 25'h8000) ),
	.q(cpu_Datain2)
);


assign cpu_Datain = biostype ? cpu_Datain2 : cpu_Datain1;

  ram8k rom8k
(
	.address(ioctl_download ? (ioctl_addr) : romAddress[12:0]),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'h8000 && ioctl_addr < 25'hA000) ),
	.q(rom8kq)
);

  ram8k rom8m
(
	.address(ioctl_download ? (ioctl_addr) : romAddress[12:0]),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'hA000 && ioctl_addr < 25'hC000) ),
	.q(rom8mq)
);

  ram8k rom8p
(
	.address(ioctl_download ? (ioctl_addr) : romAddress[12:0]),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'hC000 && ioctl_addr < 25'hE000) ),
	.q(rom8pq)
);

wire [7:0] rom8kq, rom8mq, rom8pq;


//pals
  palram pla6F
(
	.address(ioctl_download ? (ioctl_addr) : {TXTCO[4],TXTCO[3],TXTCO[2],TXTCO[1],TXTCO[0],temp8k[7],temp8m[7],temp8p[7]}),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'hE000 && ioctl_addr < 25'hE100) ),
	.q(R1)
);

  palram pla6E
(
	.address(ioctl_download ? (ioctl_addr) : {TXTCO[4],TXTCO[3],TXTCO[2],TXTCO[1],TXTCO[0],temp8k[7],temp8m[7],temp8p[7]}),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'hE100 && ioctl_addr < 25'hE200) ),
	.q(G1)
);

  palram pla6D
(
	.address(ioctl_download ? (ioctl_addr) : {TXTCO[4],TXTCO[3],TXTCO[2],TXTCO[1],TXTCO[0],temp8k[7],temp8m[7],temp8p[7]}),
	.clock(clk_sys),
	.data(ioctl_dout),
	.wren(ioctl_wr && ioctl_index==0 && (ioctl_addr >= 25'hE200 && ioctl_addr < 25'hE300) ),
	.q(B1)
);

////

reg HBD;

reg [8:0] Hcounter;
reg [7:0] Vcounter;

wire VBlankn;
wire HBlankn;

wire ssync;

wire [10:0] VramAddress;
wire [13:0] romAddress;
reg [7:0] TCA;
reg [7:0] chardata8p;
reg [7:0] chardata8m;
reg [7:0] chardata8k;

reg [7:0] temp8p;
reg [7:0] temp8m;
reg [7:0] temp8k;
reg [4:0] TXTCO;

wire cinv;
wire clear;

assign VramAddress = {Vcounter[7],Vcounter[6],Vcounter[5],Vcounter[4],Vcounter[3],Hcounter[7],Hcounter[6],Hcounter[5],Hcounter[4],Hcounter[3],Hcounter[2]};
assign romAddress = {TD[2],TD[1],TD[0],TCA,Vcounter[2],Vcounter[1],Vcounter[0]};

assign ssync = ~(~Hcounter[5]&&Hcounter[4]&&HBlank)||(~Vcounter[2]&&Vcounter[3]&Vcounter[4]&&VBlank);//5k 74ls55

//assign HSync = (Hcounter[4] && ~Hcounter[5] && HBlank) ? 1'b0 : 1'b1;

assign HSync = ~(Hcounter >= 9'd268 && Hcounter < 9'd300);//current?

assign VSync = ~(Vcounter >= 8'hF8 && Vcounter <=  8'hFB);

assign HBlankn = ~HBlank;
//assign clear = (HBDn[5] & VBlankn & SDCS);//1'b1;
//assign clear = (HBDn[3] & VBlankn & SDCS);//countertop
assign clear = (VBlankn & SDCS);//changed

assign cinv = ~Hcounter[2];

always @(posedge clk_sys) begin
    if (!cinv) begin
        chardata8p <= rom8pq;
        chardata8m <= rom8mq;
        chardata8k <= rom8kq;
    end
end

/*	
	//74ls11 at  5p and 74ls74a at5m
	always@(posedge Vcounter[4])
	begin	
		VBlank  <= (Vcounter[5] & Vcounter[6] & Vcounter[7]);
		VBlankn <= ~(Vcounter[5] & Vcounter[6] & Vcounter[7]);
	end
*/
assign VBlank = (Vcounter >= 8'hF0) || (Vcounter <= 8'h0F);
assign VBlank240 = (Vcounter >= 8'hF8) || (Vcounter <= 8'h07);
assign VBlankn = ~VBlank;
	
reg dotclk_last;
wire dot_rising = (ce_nes && !dotclk_last); // High for one clk_sys cycle on rising edge
wire dot_falling = (!ce_nes && dotclk_last);//

always @(posedge clk_sys) begin
    dotclk_last <= ce_nes;
end	

always @(posedge clk_sys) begin
    if (reset) begin
        Hcounter <= 0;
        Vcounter <= 0;
        HBlank   <= 1'b0;
    end 
    else if (dot_rising) begin // Only move the logic when the Dot Clock ticks
        Hcounter <= Hcounter + 9'd1;

        //if (Hcounter < 9'd4 || Hcounter > 9'd259) begin
        if (Hcounter < 9'd6 || Hcounter > 9'd261) begin
            HBlank <= 1'b1;				
        		if (Hcounter == 9'd340) begin//9'd326) begin//9'd327) begin //this fixed the wave
        			Hcounter <= 0;
        			Vcounter <= Vcounter + 8'd1;
        		end				
        end else begin
            HBlank <= 1'b0;
        end
    end	 
end

//original
/*
	always@(posedge Hcounter[2]) 
	begin
		TCA <= TD;
	end
*/

reg hcount_bit_last;

always @(posedge clk_sys) begin
    if (reset) begin
        TCA <= 8'd0;
        hcount_bit_last <= 1'b0;
    end else begin
        hcount_bit_last <= Hcounter[2];        
        if (Hcounter[2] && !hcount_bit_last) begin //Rising edge of Hcounter[2]
            TCA <= TD;
        end
    end
end

always @(posedge clk_sys) begin
    if (reset) begin
        TXTCO <= 5'd0;
        temp8p <= 8'd0;
        temp8m <= 8'd0;
        temp8k <= 8'd0;
    end 
    else if (dot_falling) begin	 
		//74ls194A at 6Q, 6R
		if (!clear) begin	
			TXTCO <= 5'd0;
		end else if (Hcounter[2] && Hcounter[1] && ~Hcounter[0]) begin
			TXTCO <= TD[7:3];
		end		
		
		//74ls299 at 7Q, 7N, 7L
		if (!clear) begin
			temp8p <= 8'd0;
			temp8m <= 8'd0;
			temp8k <= 8'd0;
		end else if (Hcounter[2] && Hcounter[1] && ~Hcounter[0]) begin
			temp8p <= chardata8p;
			temp8m <= chardata8m;
			temp8k <= chardata8k;
		end else begin
			temp8p <= {temp8p[6:0], 1'b0};//test
			temp8m <= {temp8m[6:0], 1'b0};
			temp8k <= {temp8k[6:0], 1'b0};
		end	 
    end 
	 
end	 



//74ls164 at 5Q
reg [7:0] HBDn;

//always@(posedge Dotclk)
//begin
	//HBDn <= {HBDn[6:0], HBlankn};
//end


always @(posedge clk_sys) begin
     if (reset) begin
			HBDn <= 8'd0;
     end else if (dot_rising) begin 
		HBDn <= {HBDn[6:0], HBlankn};
	  end
	 
end	
	
///ram
//PCHU-21-18 2060 TMM2115BP-15 2K-Byte RAM 150ns (2K)
//PCHU-21-19 2061 HM6116 ASP-20 2K-Byte RAM 200ns (4K, 8R, 8V)
//PCHU-21-20 4811 TC5517 CPL-20 2K-Byte C-MOS RAM 200ns (8W)
	
wire [7:0] cpuramq;
wire [7:0] cmosramq;	
wire [7:0] vramq;	
	
//2kB RAM for RAM (8v)
ram2k cpuram (
	.address(cpu_A[10:0]),
	.clock(clk_sys),
	.data(cpu_Dout),
	.wren(~ram8vCSn && ~MreqWRn),
	.q(cpuramq)
);	

//2kB RAM for cmosRAM (8W)
ram2k cmosram (
	.address({(cpu_A[10] & bupKEY),cpu_A[9:0]}),
	.clock(clk_sys),
	.data(cpu_Dout),
	.wren(~ram8wCSn && ~MreqWRn),
	.q(cmosramq)
);	

//2kB RAM for VRAM (8R)
ram2k vram (
	.address(VramAddr[10:0]),
	.clock(clk_sys),
	.data(bufferdata_out),
	.wren(~vramCS && ~vramWE),
	.q(vramq)
);

/////////////////////////////////////////////////////////////////
//z80

//Memory Map
//----------
//0000 - 3fff = Program ROM (8T)
//8000 - 87ff = RAM (8V)
//8800 - 8fff = RAM (8W)
//9000 - 97ff = SRAM (8R - Videoram)
//Cxxx = /INST ROM SEL
//Exxx = /IDSEL

wire cpu_nRD;
wire cpu_nWR;
wire cpu_nIO;
wire cpu_nMR;

//74ls00 6u	
wire MreqRDn = ~((~cpu_nMR) & (~cpu_nRD));
wire MreqWRn = ~((~cpu_nMR) & (~cpu_nWR));
wire IORDn   = ~((~cpu_nIO) & (~cpu_nRD));
wire IOWRn   = ~((~cpu_nIO) & (~cpu_nWR));

//74ls139 6t - 1sthalf
wire instRomSelectn = ~(cpu_A[15] & cpu_A[14] & ~cpu_A[13]);//C000 - DFFF /INST ROM SEL
wire IDSELn = ~(cpu_A[15] & cpu_A[14] & cpu_A[13]);//E000 - FFFF /IDSEL

//74ls139 6t - 2ndhalf	
wire ram8vCSn = ~(cpu_A[15] & ~cpu_A[14] & ~cpu_A[13] & ~cpu_A[12] & ~cpu_A[11]);//8000 - 87FF RAM (8V)
wire chip6t1n = ~(cpu_A[15] & ~cpu_A[14] & ~cpu_A[13] & ~cpu_A[12] & cpu_A[11]);//8800 - 8FFF RAM (8W)
wire chip6t2n = ~(cpu_A[15] & ~cpu_A[14] & ~cpu_A[13] & cpu_A[12] & ~cpu_A[11]);//9000 - 97FF SRAM (8R - Videoram)

//74hc10 8y	
wire ram8wCSn = ~((~cpu_nMR) & (~chip6t1n));//missing pst518a

//74ls157 7s,7t,7u	
wire [10:0]VramAddr = SDCS ? VramAddress : cpu_A[10:0] ;//fix

//74ls157 7v
wire vramCS = SDCS ? 1'b0 : chip6t2n;
wire vramWE = SDCS ? 1'b1 : MreqWRn;
wire vramOE = SDCS ? 1'b0 : 1'b1;

//74ls244 8s
wire [7:0] bufferdata_out = SDCS ? 8'hFF : cpu_Dout;	

wire [7:0] TD = vramq;

//74ls109a at 4y
/*
reg nmiQ;
always @(posedge VBlank or negedge nmeEI) begin
     if (!nmeEI) begin
         nmiQ <= 1'b1; // NMI sets the flip-flop to 1
     end else begin
         nmiQ <= 1'b0; // vblank resets the flip-flop to 0
     end
end
*/

reg nmiQ;
always @(posedge clk_sys) begin
    if (reset) begin
        nmiQ <= 1'b1;
    end else begin
        if (!nmeEI) begin
            nmiQ <= 1'b1;
        end else if (VBlank) begin
            nmiQ <= 1'b0;
        end
    end
end
	
///////////////
	
//page C

//74ls139 7h - 1sthalf
wire inputSEL0 = ~(~IORDn & ~cpu_A[0] & ~cpu_A[1]);
wire inputSEL1 = ~(~IORDn & cpu_A[0] & ~cpu_A[1]);
wire inputSEL2 = ~(~IORDn & ~cpu_A[0] & cpu_A[1]); 
wire detectCLR = ~(~IORDn & cpu_A[0] & cpu_A[1]);

//74ls139 7h - 2ndhalf
wire outputSEL0 = ~(~IOWRn & ~cpu_A[3] & ~cpu_A[4]);
wire outputSEL1 = ~(~IOWRn &  cpu_A[3] & ~cpu_A[4]);


//74ls259 7d
reg [7:0] Q7D;
	
/*
always @* begin
  if (reset) begin//!CLR
      Q7D = 8'b0;
  end else if (~outputSEL0) begin
      Q7D[cpu_A[2:0]] = cpu_Dout[0];
  end
end
*/	

always @(posedge clk_sys) begin
	if (reset) begin
		Q7D <= 8'b0;
	end else if (~outputSEL0) begin
		Q7D[cpu_A[2:0]] <= cpu_Dout[0];
	end
end

//74ls259 7e
reg [7:0] Q7E;
	
/*
always @* begin
  if (reset) begin//!CLR
      Q7E = 8'b0;
  end else if (~outputSEL1) begin
      Q7E[cpu_A[2:0]] = cpu_Dout[0];
  end
end
*/	

always @(posedge clk_sys) begin
	if (reset) begin
		Q7E <= 8'b0;
	end else if (~outputSEL1) begin
		Q7E[cpu_A[2:0]] <= cpu_Dout[0];
	end
end

wire SDCS = Q7D[0];
assign cntrlMASKn = Q7D[1];	
assign displayMASKn = Q7D[2];
assign soundMASKn = Q7D[3];
assign gameRESn = Q7D[4];
assign gameSTOPn = Q7D[5];
assign gameInstn = Q7D[6];//countertop

wire nmeEI = Q7E[0];
wire dogDI = Q7E[1];
assign ppuRES = Q7E[2];
wire [3:0]CSEL = {Q7E[6:3]};
assign cartSel = CSEL;
// a cartridge is in the selected slot (slots 10-15 and empty slots read as nothing)
wire slotHere = (CSEL < 4'd10) && slotsLoaded[CSEL];
wire bupKEY = Q7E[7];

wire NCtest = 1'b1;                     // R99 fitted
wire cab5   = cabinet & ~biostype;      // single BIOS, 5 Buttons: Reset line closed at rest
// 4 Buttons has no Reset button: the joystick's Reset presses Channel Select and Enter together instead
wire cab4_rst = ~biostype & ~cab5 & btnReset;

wire CHSel = ~(btnChannel | cab4_rst);  // CHANNEL SELECT button (joystick "Channel" or keyboard), 0 = pressed
wire enter = ~(btnEnter   | cab4_rst);  // ENTER button

wire resetM = ~(cab5 ^ (btnReset & ~cab4_rst));
wire intDetect;

wire service = ~btnService;
wire coin1 = ~btnCoin1;
wire coin2 = 1'b1;

wire [7:0]dips1 = ~pckSW1;
wire [7:0]dips2 = ~pckSW2;

wire [7:0]inputDD =  !inputSEL0 ? {~coin1,~service,~coin2,NCtest,~intDetect,~resetM,~enter,~CHSel} :	
							!inputSEL1 ? ~dips1 : 
							!inputSEL2 ? ~dips2 : 8'hFF;//8'bz;

//74ls42 at 4T
reg  [9:0] Channeln;

always @(*) begin
    Channeln = 10'b1111111111;    
    case (CSEL)
        4'd0: Channeln[0] = 1'b0;
        4'd1: Channeln[1] = 1'b0;
        4'd2: Channeln[2] = 1'b0;
        4'd3: Channeln[3] = 1'b0;
        4'd4: Channeln[4] = 1'b0;
        4'd5: Channeln[5] = 1'b0;
        4'd6: Channeln[6] = 1'b0;
        4'd7: Channeln[7] = 1'b0;
        4'd8: Channeln[8] = 1'b0;
        4'd9: Channeln[9] = 1'b0;       
        default: Channeln = 10'b1111111111; // For values 10-15, all outputs stay 1'b1
    endcase
end
	 
//74ls244 at 6B
wire [7:0] ledboard = {IOWRn,cpu_A[0],cpu_A[1],cpu_A[4],cpu_Dout[0],cpu_Dout[1],cpu_Dout[2],cpu_Dout[3]};

// Countertop LED board (PCK-01-LED): a 74HCT138 decodes /IOWR with AD4 (C),
// AD1 (B), AD0 (A); Y7..Y4 are the latch enables of four 74HC4511 BCD to
// 7-segment latches, which take DD3..DD0 while LE is low:
//   AD4 = 1, AD1:AD0 = 3: x10^3 (MSD)   2: x10^2   1: x10^1   0: x10^0 (LSD)
reg [3:0] led_d3 = 4'hF, led_d2 = 4'hF, led_d1 = 4'hF, led_d0 = 4'hF;   // blank until written
always @(posedge clk_sys) begin
	if (!IOWRn && cpu_A[4]) begin
		case (cpu_A[1:0])
			2'd3: led_d3 <= cpu_Dout[3:0];
			2'd2: led_d2 <= cpu_Dout[3:0];
			2'd1: led_d1 <= cpu_Dout[3:0];
			2'd0: led_d0 <= cpu_Dout[3:0];
		endcase
	end
end
assign ledDigits = {led_d3, led_d2, led_d1, led_d0};
	 
wire [15:0]cpu_A;
wire [7:0]cpu_Din;
wire [7:0]cpu_Dout;
wire [7:0]cpu_Datain;
wire [7:0]cpu_Datain1;
wire [7:0]cpu_Datain2;
wire [7:0]BUTTONS1;	

T80pa #(
	.Mode(0)
) T80x  (
	.RESET_n   (!reset),
	.CLK       (clk_sys),
	.CEN_p     (ce_cpu_p),
	.CEN_n     (ce_cpu_n),		
	.WAIT_n    (1'b1),
	.INT_n     (1'b1),
	.NMI_n     (nmiQ),
	.BUSRQ_n   (1'b1),
	.MREQ_n    (cpu_nMR),
	.RD_n      (cpu_nRD),
	.WR_n      (cpu_nWR),
	.A         (cpu_A),
	.DI        (cpu_Din),
	.DO        (cpu_Dout),
	.M1_n      (),
	.IORQ_n    (cpu_nIO),
	.RFSH_n    (),
	.HALT_n    (),
	.BUSAK_n   (),
	.OUT0      (1'b0)
);

wire ROM_READ = (~cpu_A[15] & ~MreqRDn);
wire RAM_READ = (~ram8vCSn & ~MreqRDn);
wire cmosRAM_READ = (~ram8wCSn & ~MreqRDn);

wire instRom_READ = slotHere & (~instRomSelectn & ~MreqRDn);
wire IDSELn_READ = slotHere & (~IDSELn & ~MreqRDn);
wire Inputn_READ = (~inputSEL0 | ~inputSEL1 | ~inputSEL2);

wire[7:0] instData = romread1;
//wire[7:0] IDData = {3'bzzz,~counter_a5,~rp5h01data,3'bzzz};
wire[7:0] IDData = {3'b111,rp5h01counter,~rp5h01data,3'b111};
								
assign cpu_Din = ROM_READ ? cpu_Datain :
					  RAM_READ ? cpuramq :
					  cmosRAM_READ	? cmosramq :
					  instRom_READ ? instData  :
					  IDSELn_READ ? IDData :					  
					  Inputn_READ ? inputDD :
					  
`ifdef VERILATOR
					  8'hFF;   // sim only: Quartus drops this tri-state and wires in inputDD, which is FF when idle
`else
					  8'bZZZZZZZZ;		
`endif

/////////////////////////////////////////////////

//74ls175 at 4S

wire idWRclk = IDSELn | MreqWRn;//5P
wire idRDclk = IDSELn | MreqRDn;//5P

reg [2:0] q_reg;
/*
//original
    always @(posedge idWRclk or posedge reset) begin
        if (reset) begin
            q_reg <= 3'b000;
        end else begin
            q_reg <= {cpu_Dout[4],cpu_Dout[3],cpu_Dout[0]};
        end
    end
*/	

reg idWRclk_last;

always @(posedge clk_sys) begin
    if (reset) begin
        q_reg <= 3'b000;
        idWRclk_last <= 1'b0;
    end else begin
        idWRclk_last <= idWRclk;
        if (idWRclk && !idWRclk_last) begin//rising edge
            q_reg <= {cpu_Dout[4], cpu_Dout[3], cpu_Dout[0]};
        end
    end
end

/*
//original
// 74LS74 (7K)
    reg ff_7k;
    always @(posedge ls164_out or negedge detectCLR) begin
        if (!detectCLR) ff_7k <= 1'b0;
        else ff_7k <= 1'b1; // D is tied High
    end
*/

reg ff_7k;
reg ls164_last;

always @(posedge clk_sys) begin
    if (reset) begin
        ff_7k <= 1'b0;
        ls164_last <= 1'b0;
    end else begin
        ls164_last <= ls164_out;
        if (!detectCLR) begin
            ff_7k <= 1'b0;
        end else if (ls164_out && !ls164_last) begin// posedge of ls164_out
            ff_7k <= 1'b1; // D is tied High
        end
    end
end

assign intDetect = ff_7k;

// 74LS164 (8H)
reg [7:0] shift_reg;

always @(posedge clk_sys) begin
    if (reset) begin
			shift_reg   <= 8'd0;
    end else if (dot_rising) begin 
			shift_reg <= {shift_reg[6:0], nNMI};
    end
end

wire ls164_out = ~(~(shift_reg[0] & shift_reg[4])); // Equivalent to (QA & QE)	 

reg ls164_out_d;
reg q_left_d;

reg q_left;  
reg q_right; 

always @(posedge clk_sys) begin
    ls164_out_d <= ls164_out;
    q_left_d    <= q_left;

    if (!gameRESn) begin
        q_left  <= 1'b1;
        q_right <= 1'b1;
    end else begin
        // Left Flip-Flop Triggers only on the rising edge of ls164_out
        if (ls164_out && !ls164_out_d) begin
            q_left <= gameSTOPn;
        end
        // Right Flip-Flop (7J, pins 1-6)
        if (dot_rising) begin
            q_right <= q_left;
        end
    end
end

// 74LS00  8J
assign SPECIALn = ~(q_right & q_right); //equivalent SPECIAL = ~q_right;	

//////////
// rp5h01
 
wire rp5h01data;
wire rp5h01counter = ~counter_a5;//inverted at 5S 74ls368a
wire rp5h01reset = q_reg[0];//bit0
wire rp5h01clk = ~q_reg[1];//bit3
wire rp5h01test = ~q_reg[2];//bit4
wire reset1 = ~rp5h01reset;//inverted at 5S 74ls368a
wire test = ~rp5h01test;
wire dataclk = ~rp5h01clk;
wire counter_a5;
wire [6:0] counter_masked; 
wire [7:0] keyq; 

//10 games: one 16 byte security PROM per slot, game n at n * 0x10. 
reg  [7:0] key10_mem [0:255];
reg  [7:0] key10_q0, key10_q;
wire [7:0] key10_addr = ioctl_download ? ioctl_addr[7:0] : {CSEL, counter_masked[6:3]};
always @(posedge clk_sys) begin
	if (ioctl_wr && ioctl_index==3 && (ioctl_addr < 25'hA0)) key10_mem[key10_addr] <= ioctl_dout;
		key10_q0 <= key10_mem[key10_addr];
		key10_q  <= key10_q0;
end
assign keyq = key10_q;
  
wire [9:0] rp_data, rp_a5;
wire [6:0] rp_cm [0:9];
genvar gi;
generate
  for (gi = 0; gi < 10; gi = gi + 1) begin : cart
    rp5h01 rp5h01_n (
      .clk       (clk_sys),
      .reset1    (reset1),
      .CEn       (Channeln[gi]),
      .dataclk   (dataclk),
      .test      (test),
      .data_out  (rp_data[gi]),
      .counter_a5(rp_a5[gi]),
      .counter_masked(rp_cm[gi]),
      .keyq(keyq)
    );
  end
endgenerate
assign rp5h01data     = (CSEL < 4'd10) ? rp_data[CSEL] : 1'b1;
assign counter_a5     = (CSEL < 4'd10) ? rp_a5[CSEL]   : 1'b1;
assign counter_masked = (CSEL < 4'd10) ? rp_cm[CSEL]   : 7'd0;

endmodule
