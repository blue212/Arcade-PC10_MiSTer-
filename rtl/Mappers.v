//============================================================================
// PlayChoice-10 cartridge mappers.
// Copyright (c) 2026 Blue212
//============================================================================

module Mappers (
	input             Clk,
	input             Reset,
	input      [15:0] CPU_AddressBus,
	input       [7:0] CPU_DataBus,
	input      [13:0] PPU_AddressBus,
	input       [7:0] BA,
	input       [3:0] Mapper,
	input             Mirroring,
	input             M2,
	input             CPURnW,
	input             PPU_nRD,
	input       [7:0] cpuCSn,

	output reg [17:0] CPUAddr,      // PRG ROM address
	output reg [17:0] PPUAddr,      // CHR ROM / RAM address
	output reg        CIRAMA10,     // nametable A10 (mirroring)
	output reg        workramEN,    // $6000-$7FFF work RAM
	output reg        useCHRram,
	output            nROMSEL,
	output     [17:0] chr_addr7,    // MMC3 CHR address (TQROM CHR RAM)
	output            fourScreen,
	output reg        mmc3_irq
);
///////////////////////////////////////////////////////////////   
//mappers
  
//reg useCHRram;   // port
wire irq6;  
 
wire [17:0] prg_addr1;
wire [16:0] chr_addr1;	 
 
wire [16:0] prg_addr2;
wire [16:0] chr_addr2;	 
 
wire [16:0] prg_addr3;
wire [16:0] chr_addr3;	
 
wire [17:0] prg_addr4;
wire [16:0] chr_addr4;

wire [16:0] prg_addr5;
wire [16:0] chr_addr5;		

wire [18:0] prg_addr6;
wire [16:0] chr_addr6;

wire [17:0] prg_addr7;
//wire [17:0] chr_addr7;   // port

wire [16:0] prg_addr9;
wire [16:0] chr_addr9;

always @(*) begin
	useCHRram = 1'b0;
	workramEN = 1'b0;
	if (Mapper == 4'd1) begin//cnrom
		useCHRram = 1'b0;	
		CPUAddr = {2'b0,CPU_AddressBus[14:0]};
		PPUAddr = {2'b0,CNROMq[1:0],PPU_AddressBus[12:8], BA};		
		CIRAMA10 = Mirroring ? PPU_AddressBus[10] : PPU_AddressBus[11];  // v/h?
		
	end else if (Mapper == 4'd2) begin//unrom
		useCHRram = 1'b1;	
		CPUAddr = {(UNROMq[2]|CPU_AddressBus[14]),(UNROMq[1]|CPU_AddressBus[14]),(UNROMq[0]|CPU_AddressBus[14]),CPU_AddressBus[13],CPU_AddressBus[12:0]};
		PPUAddr = {4'b0,PPU_AddressBus[12:8], BA};		
		CIRAMA10 = Mirroring ? PPU_AddressBus[10] : PPU_AddressBus[11];  // v/h?	
		
	end else if (Mapper == 4'd3) begin//m87 goonies
		useCHRram = 1'b0;
		CPUAddr = {1'b0,CPU_AddressBus[15:0]} - 17'h8000;
		PPUAddr = {2'b0,chrsel3,PPU_AddressBus[12:8], BA};
		CIRAMA10 = Mirroring ? PPU_AddressBus[10] : PPU_AddressBus[11];  // v/h?
		
	end else if (Mapper == 4'd4) begin//mmc1 with chrram and wram?
		useCHRram = 1'b1;
		CPUAddr = prg_addr1[16:0];
		PPUAddr = chr_addr1[16:0];
		CIRAMA10 = mirroring1; //test
		workramEN = !cpuCSn[3] && !CPURnW && !PPUAddr[16];		

	end else if (Mapper == 4'd5) begin//mmc2
		useCHRram = 1'b0;	
		CPUAddr = prg_addr9[16:0];
		PPUAddr = chr_addr9[16:0];
		CIRAMA10 = mirroring9 ? PPU_AddressBus[11] : PPU_AddressBus[10];
		workramEN = !cpuCSn[3] && !CPURnW;		

	end else if (Mapper == 4'd6) begin//mmc1
		useCHRram = 1'b0;
		CPUAddr = prg_addr1[17:0];
		PPUAddr = chr_addr1[16:0];
		CIRAMA10 = mirroring1;	
		workramEN = !cpuCSn[3] && !CPURnW;	//for baseball stars

	end else if (Mapper == 4'd7) begin//mmc3
		useCHRram = 1'b0;
		CPUAddr = prg_addr7[17:0];
		PPUAddr = chr_addr7[17:0];
		CIRAMA10 =(mirroring7 ? PPU_AddressBus[11] : PPU_AddressBus[10]);
		workramEN = !cpuCSn[3] && !CPURnW;		
		
	end else if (Mapper == 4'd8) begin//four screen mirroring, MMC3
		useCHRram = 1'b0;
		CPUAddr = prg_addr7[17:0];
		PPUAddr = chr_addr7[17:0];
		CIRAMA10 = PPU_AddressBus[10];
		workramEN = !cpuCSn[3] && !CPURnW;//not used	
		
	end else if (Mapper == 4'd9) begin//mmc3 + chrram - TQROM (119)
		useCHRram = CHRramCE;//1'b1;
		CPUAddr = prg_addr7[17:0];
		PPUAddr = chr_addr7[17:0];
		CIRAMA10 =(mirroring7 ? PPU_AddressBus[11] : PPU_AddressBus[10]);
		workramEN = !cpuCSn[3] && !CPURnW;			

	end else if (Mapper == 4'hA) begin//mapper 7 Axrom
		useCHRram = 1'b1;	
		CPUAddr = {prgselA,CPU_AddressBus[14:0]};
		PPUAddr = {4'b0,PPU_AddressBus[12:8], BA};
		CIRAMA10 = MirroringA;	

	end else if (Mapper == 4'hB) begin//mmc1 with wram and chrram	
		useCHRram = 1'b1;
		CPUAddr = prg_addr1[17:0];
		PPUAddr = chr_addr1[16:0];
		CIRAMA10 = mirroring1;	
		workramEN = !cpuCSn[3] && !CPURnW;
		
	end else begin// default to mapper 0 ()
		useCHRram = 1'b0;	
		CPUAddr = {2'b0,CPU_AddressBus[14:0]};		
		PPUAddr = {4'b0,PPU_AddressBus[12:8], BA};
		CIRAMA10 = Mirroring ? PPU_AddressBus[10] : PPU_AddressBus[11];  // v/h?		
	end	 
end  

///////////////////////////////////////////////////////////////
//mapper 2 - unrom
  
assign nROMSEL = ~(M2 && CPU_AddressBus[15]);

reg        cart_wr_d;
reg  [7:0] cart_wr_data;
reg [15:0] cart_wr_addr;
wire       cart_wr     = !CPURnW && M2 && (CPU_AddressBus[15] || CPU_AddressBus[15:13] == 3'b011);
wire       cart_wr_stb = cart_wr_d && !cart_wr;

always @(posedge Clk) begin
	cart_wr_d <= cart_wr;
	if (cart_wr) begin
		cart_wr_data <= CPU_DataBus;
		cart_wr_addr <= CPU_AddressBus;
	end
end
reg [2:0] UNROMq;

//74ls161
//always @(posedge nROMSEL) begin
//	if (!CPURnW) begin
//		UNROMq <= CPU_DataBus[2:0];
//	end
//end  

always @(posedge Clk) begin
	if (cart_wr_stb && cart_wr_addr[15]) begin
		UNROMq <= cart_wr_data[2:0];
	end
end  

///////////////////////////////////////////////////////////////
//mapper 3 - cnrom
  
   
reg [1:0] CNROMq;

//74ls161
//always @(posedge nROMSEL) begin
//	if (!CPURnW) begin
//		CNROMq <= CPU_DataBus[1:0];
//	end
//end  

always @(posedge Clk) begin
	if (cart_wr_stb && cart_wr_addr[15]) begin
		CNROMq <= cart_wr_data[1:0];
	end
end 

///////////////////////////////////////////////////////////////
//mapper 87 -
   
reg [1:0] chrsel3;

always @(posedge Clk) begin
	if (cart_wr_stb && (cart_wr_addr[15:13] == 3'b011)) begin//writes to 6000-7fff
		chrsel3[1] <= cart_wr_data[0];
		chrsel3[0] <= cart_wr_data[1];
	end
end 

///////////////////////////////////////////////////////////////
//mapper 7 - Axrom
  
   
reg [2:0] prgselA;
reg MirroringA;

always @(posedge Clk) begin
	if (cart_wr_stb && cart_wr_addr[15]) begin//writes to 8000-ffff
		prgselA <= cart_wr_data[2:0];
		MirroringA <= cart_wr_data[4];
	end
end

///////////////////////////////////////////////////////////////
// mmc1
   
reg [4:0] shift_regm1;
reg [2:0] shift_count1;

reg [4:0] control1;       // 8000–9FFF
reg [4:0] chr_bank0_1;    // A000–BFFF
reg [4:0] chr_bank1_1;    // C000–DFFF
reg [4:0] prg_bank_1;     // E000–FFFF

reg mirroring1;
 
always @(posedge Clk) begin
	if (Reset) begin
		shift_regm1   <= 5'b10000;
		shift_count1 <= 0;
		control1     <= 5'b11100; //default: 16 KB PRG, switch upper, 8 KB CHR
		chr_bank0_1   <= 0;
		chr_bank1_1   <= 0;
		prg_bank_1    <= 0;
	end else if (cart_wr_stb && cart_wr_addr[15]) begin
		if (cart_wr_data[7]) begin // reset to default
			shift_regm1   <= 5'b10000;
			shift_count1 <= 0;
			control1[4:2] <= 3'b111; 
		end else begin
			shift_regm1 <= {cart_wr_data[0], shift_regm1[4:1]};
			shift_count1 <= shift_count1 + 1'b1;
		
			if (shift_count1 == 4) begin//write data on 5th write and reset SR
				case (cart_wr_addr[14:13])
						2'b00: control1    <= {cart_wr_data[0], shift_regm1[4:1]};
						2'b01: chr_bank0_1 <= {cart_wr_data[0], shift_regm1[4:1]};
						2'b10: chr_bank1_1 <= {cart_wr_data[0], shift_regm1[4:1]};
						2'b11: prg_bank_1  <= {cart_wr_data[0], shift_regm1[4:1]};
				endcase
				shift_regm1   <= 5'b10000;
				shift_count1 <= 0;
			end
		end
	end
end
  
reg [3:0] prgsel1;

always @(*) begin
	prgsel1 = (control1[3] == 1'b0) ? {prg_bank_1[3:1], CPU_AddressBus[14]} : //32KB mode
												 ({control1[3:2], CPU_AddressBus[14]} == 3'b100)  ? 4'b0000 :
												 ({control1[3:2], CPU_AddressBus[14]} == 3'b101)  ? prg_bank_1[3:0] :
												 ({control1[3:2], CPU_AddressBus[14]} == 3'b110)  ? prg_bank_1[3:0] :
																													 4'b1111;
end
 
assign prg_addr1 = {prgsel1[3:0], CPU_AddressBus[13:0]};
 
assign chr_addr1 = (control1[4] == 0) ? // 8 KB mode
							{chr_bank0_1[4:1], PPU_AddressBus[12:0]} :
						 (PPU_AddressBus[12] == 0) ?
								  {chr_bank0_1, PPU_AddressBus[11:0]} :
								  {chr_bank1_1, PPU_AddressBus[11:0]};

assign mirroring1 =	(control1[1:0] == 2'b00) ? 1'b0 : // 1-screen lower bank  
							(control1[1:0] == 2'b01) ? 1'b1 : // 1-screen upper bank
							(control1[1:0] == 2'b10) ? PPU_AddressBus[10] : // vertical         
																PPU_AddressBus[11];  // horizontal															
															
/////////////////////////////////////////////////////////////// 
//MMC2 (Mapper 9)

// PRG (8 KB bank at $8000)
reg [3:0] prg_bank_8000_9;

// CHR banks (4 KB each)
reg [4:0] chr_l0_fd;   // latch0 = FD
reg [4:0] chr_l0_fe;   // latch0 = FE
reg [4:0] chr_l1_fd;   // latch1 = FD
reg [4:0] chr_l1_fe;   // latch1 = FE

// Latches
reg latch0;   // 0 = FD bank, 1 = FE bank
reg latch1;


// Mirroring (0=vertical, 1=horizontal)
reg mirroring9;

// CPU register writes
always @(posedge Clk) begin
    if (cart_wr_stb && cart_wr_addr[15]) begin
        case (cart_wr_addr[15:12])

            4'hA: prg_bank_8000_9 <= cart_wr_data[3:0];   // $A000

            4'hB: chr_l0_fd <= cart_wr_data[4:0];         // $B000 latch0 FD
            4'hC: chr_l0_fe <= cart_wr_data[4:0];         // $C000 latch0 FE

            4'hD: chr_l1_fd <= cart_wr_data[4:0];         // $D000 latch1 FD
            4'hE: chr_l1_fe <= cart_wr_data[4:0];         // $E000 latch1 FE

            4'hF: mirroring9 <= cart_wr_data[0];          // $F000

            default: ;
        endcase
    end
end

// Latch trigger logic
always @(posedge Clk) begin
    if (!PPU_nRD) begin
        // LATCH 0 (left pattern table)
        // Only triggers on row 8 of tile FD/FE
        // $0FD8 → latch0 = FD (0)
        // $0FE8 → latch0 = FE (1)

        if (PPU_AddressBus == 14'h0FD8)
            latch0 <= 1'b0;
        else if (PPU_AddressBus == 14'h0FE8)
            latch0 <= 1'b1;

        // LATCH 1 (right pattern table)
        // Triggers on *every row* of tile FD/FE
        // $1FD8–$1FDF → latch1 = FD (0)
        // $1FE8–$1FEF → latch1 = FE (1)

        if (PPU_AddressBus[13:8] == 6'h1F) begin  // $1Fxx

            // FD range ($1FD8–$1FDF)
            if (PPU_AddressBus[7:4] == 4'hD &&
                PPU_AddressBus[3:0] >= 4'h8)
                latch1 <= 1'b0;

            // FE range ($1FE8–$1FEF)
            else if (PPU_AddressBus[7:4] == 4'hE &&
                     PPU_AddressBus[3:0] >= 4'h8)
                latch1 <= 1'b1;
        end
    end
end

// PRG address gen
// $8000-$9FFF = switchable
// $A000-$FFFF = fixed (last 3 banks)

assign prg_addr9 =
	(CPU_AddressBus[15:13] == 3'b100) ? {prg_bank_8000_9, CPU_AddressBus[12:0]} :   // $8000
	(CPU_AddressBus[15:13] == 3'b101) ? {4'b1101,         CPU_AddressBus[12:0]} :   // $A000 fixed
	(CPU_AddressBus[15:13] == 3'b110) ? {4'b1110,         CPU_AddressBus[12:0]} :   // $C000 fixed
	                                    {4'b1111,         CPU_AddressBus[12:0]};    // $E000 fixed

// CHR address gen

wire [4:0] chr_bank_0000 = latch0 ? chr_l0_fe : chr_l0_fd;
wire [4:0] chr_bank_1000 = latch1 ? chr_l1_fe : chr_l1_fd;

assign chr_addr9 =
    (PPU_AddressBus[12]) ?
        {chr_bank_1000, {PPU_AddressBus[11:8], BA}} :   // $1000–$1FFF
        {chr_bank_0000, {PPU_AddressBus[11:8], BA}};    // $0000–$0FFF

// CIRAM mirroring output
//assign CIRAMA10 = mirroring9 ? PPU_AddressBus[10] : PPU_AddressBus[11];

///////////////////////////////////////////////////////
//mmc3 (Mapper 4)

//   PRG/CHR = 17-bit addressing

// Registers
reg [2:0] bank_select7;
reg       prg_mode7;
reg       chr_mode7;

// PRG banks (8 KB = 13 bits - 17-bit output = {bank[5:0], CPU_A[12:0]})
reg [5:0] prg_bank_8000;
reg [5:0] prg_bank_A000;
reg [5:0] prg_bank_C000;
reg [5:0] prg_bank_E000;   // fixed last bank

// CHR banks (1 KB = 10 bits - 17-bit output = {bank[7:0], PPU_A[9:0]})
reg [7:0] chr_r0;
reg [7:0] chr_r1;
reg [7:0] chr_r2;
reg [7:0] chr_r3;
reg [7:0] chr_r4;
reg [7:0] chr_r5;

// Mirroring
reg mirroring7;

// IRQ registers
reg [7:0] irq_latch7;
reg [7:0] irq_counter7;
reg       irq_enable7;
reg       irq_reload7;

//reg mmc3_irq;   // port
//reg prev_a12;

reg [5:0] a12_filter_count;
reg       a12_armed;

wire CHRramCE;

assign fourScreen = (Mapper == 4'd8);

// CPU writes

// MMC3 register writes use the shared end-of-write capture (cart_wr_*)
wire        mmc3_wr_stb  = cart_wr_stb && cart_wr_addr[15];
wire  [7:0] mmc3_wr_data = cart_wr_data;
wire [15:0] mmc3_wr_addr = cart_wr_addr;

//reorder
always @(posedge Clk) begin


	// Filtered IRQ counter logic

	if (!PPU_AddressBus[12]) begin
		// A12 is LOW: Increment filter counter until it hits a threshold
		// 32 master clocks is long enough to ignore the rapid HBlank toggles
		// but short enough to catch the real gap between scanlines.
		if (a12_filter_count < 6'd32) begin
			a12_filter_count <= a12_filter_count + 1'b1;
		end else begin
			a12_armed <= 1'b1; // A12 has been low long enough, ARM the detector
		end
	end else begin
		// A12 is HIGH
		a12_filter_count <= 6'd0; // Reset counter
	
		// Only trigger the MMC3 logic if it was previously armed
		if (a12_armed) begin
			a12_armed <= 1'b0; // Consume the edge
	
			// Standard MMC3 Counter Logic
			if (irq_counter7 == 0 || irq_reload7) begin
					// RELOAD CASE
					irq_counter7 <= irq_latch7;
					irq_reload7 <= 1'b0;
	
					if (irq_enable7 && irq_latch7 == 0) begin
						mmc3_irq <= 1'b1;
					end
			end else begin
					// DECREMENT CASE
					irq_counter7 <= irq_counter7 - 8'd1;
					
					if (irq_enable7 && (irq_counter7 == 8'd1)) begin
						mmc3_irq <= 1'b1;
					end
			end
		end
	end

   // other
	if (mmc3_wr_stb) begin
		case (mmc3_wr_addr[15:13])

			3'b100: begin
				// $8000 / $8001
				if (!mmc3_wr_addr[0]) begin
					bank_select7 <= mmc3_wr_data[2:0];
					prg_mode7    <= mmc3_wr_data[6];
					chr_mode7    <= mmc3_wr_data[7];
				end else begin
					case (bank_select7)
						3'd0: chr_r0 <= mmc3_wr_data;
						3'd1: chr_r1 <= mmc3_wr_data;
						3'd2: chr_r2 <= mmc3_wr_data;
						3'd3: chr_r3 <= mmc3_wr_data;
						3'd4: chr_r4 <= mmc3_wr_data;
						3'd5: chr_r5 <= mmc3_wr_data;
						3'd6: begin prg_bank_8000 <= mmc3_wr_data[5:0];
						//if (Mapper == 4'd9) CHRramCE <= mmc3_wr_data[6];
						end
						3'd7: prg_bank_A000 <= mmc3_wr_data[5:0];
					endcase
				end
			end

			3'b101: begin
				// $A000 / $A001
				if (!mmc3_wr_addr[0])
					mirroring7 <= mmc3_wr_data[0];//(0: horizontal (A10); 1: vertical (A11))
			end

			3'b110: begin
				// $C000 / $C001
				if (!mmc3_wr_addr[0])
					irq_latch7 <= mmc3_wr_data;
				else begin
					//irq_counter7 <= irq_latch7;
					//irq_counter7 <= 8'h00;  // reload happens on next A12 rise
					irq_reload7 <= 1'b1;
				end	
			end

			3'b111: begin
				// $E000 / $E001
				if (!mmc3_wr_addr[0]) begin
					irq_enable7 <= 1'b0;
					mmc3_irq   <= 1'b0;					
				end else begin
					irq_enable7 <= 1'b1;
				end
			end

		endcase
	end	
end


// For 256 KB PRG ROM
localparam [5:0] PRG_LAST_BANK   = 6'd31; // (-1)
localparam [5:0] PRG_SECOND_LAST = 6'd30; // (-2)													
													
// PRG bank selection according to MMC3 mode bit (D6 of $8000)
wire [5:0] sel_8000 = prg_mode7 ? PRG_SECOND_LAST : prg_bank_8000;
wire [5:0] sel_A000 = prg_bank_A000;
wire [5:0] sel_C000 = prg_mode7 ? prg_bank_8000 : PRG_SECOND_LAST;
wire [5:0] sel_E000 = PRG_LAST_BANK;   // always fixed													
													
assign prg_addr7 =
    (CPU_AddressBus[15:13] == 3'b100) ? {sel_8000, CPU_AddressBus[12:0]} :
    (CPU_AddressBus[15:13] == 3'b101) ? {sel_A000, CPU_AddressBus[12:0]} :
    (CPU_AddressBus[15:13] == 3'b110) ? {sel_C000, CPU_AddressBus[12:0]} :
                                        {sel_E000, CPU_AddressBus[12:0]};
// CHR bank decode (1 KB units)

// CHR mode swaps the 0x0000–0x0FFF and 0x1000–0x1FFF halves

wire [7:0] chr_0000 = chr_mode7 ? chr_r2 : {chr_r0[7:1],1'b0};
wire [7:0] chr_0400 = chr_mode7 ? chr_r3 : {chr_r0[7:1],1'b1};
wire [7:0] chr_0800 = chr_mode7 ? chr_r4 : {chr_r1[7:1],1'b0};
wire [7:0] chr_0C00 = chr_mode7 ? chr_r5 : {chr_r1[7:1],1'b1};

wire [7:0] chr_1000 = chr_mode7 ? {chr_r0[7:1],1'b0} : chr_r2;
wire [7:0] chr_1400 = chr_mode7 ? {chr_r0[7:1],1'b1} : chr_r3;
wire [7:0] chr_1800 = chr_mode7 ? {chr_r1[7:1],1'b0} : chr_r4;
wire [7:0] chr_1C00 = chr_mode7 ? {chr_r1[7:1],1'b1} : chr_r5;

// Determine which bank index is currently selected by the PPU
wire [7:0] active_chr_bank = 
    (PPU_AddressBus[12:10] == 3'b000) ? chr_0000 :
    (PPU_AddressBus[12:10] == 3'b001) ? chr_0400 :
    (PPU_AddressBus[12:10] == 3'b010) ? chr_0800 :
    (PPU_AddressBus[12:10] == 3'b011) ? chr_0C00 :
    (PPU_AddressBus[12:10] == 3'b100) ? chr_1000 :
    (PPU_AddressBus[12:10] == 3'b101) ? chr_1400 :
    (PPU_AddressBus[12:10] == 3'b110) ? chr_1800 :
                                       chr_1C00;
// Mapper 119 specific: Bit 6 toggles RAM
assign CHRramCE = (Mapper == 4'd9) && active_chr_bank[6];

// 18-bit CHR address output
assign chr_addr7 = CHRramCE ? 
    // CHR-RAM Path: 8KB total (Uses bank bits 2:0)
    {5'b0, active_chr_bank[2:0], PPU_AddressBus[9:0]} : 
    // CHR-ROM Path: Up to 256KB total (Full 8-bit bank index)
    {active_chr_bank, PPU_AddressBus[9:0]};												

// Mirroring (optional)
// assign CIRAMA10 = mirroring ? PPU_AddressBus[10] : PPU_AddressBus[11];

endmodule
