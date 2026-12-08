module vga_driver_to_frame_buf	(
    	//////////// ADC //////////
	//output		          		ADC_CONVST,
	//output		          		ADC_DIN,
	//input 		          		ADC_DOUT,
	//output		          		ADC_SCLK,

	//////////// Audio //////////
	//input 		          		AUD_ADCDAT,
	//inout 		          		AUD_ADCLRCK,
	//inout 		          		AUD_BCLK,
	//output		          		AUD_DACDAT,
	//inout 		          		AUD_DACLRCK,
	//output		          		AUD_XCK,

	//////////// CLOCK //////////
	//input 		          		CLOCK2_50,
	//input 		          		CLOCK3_50,
	//input 		          		CLOCK4_50,
	input 		          		CLOCK_50,

	//////////// SDRAM //////////
	//output		    [12:0]		DRAM_ADDR,
	//output		     [1:0]		DRAM_BA,
	//output		          		DRAM_CAS_N,
	//output		          		DRAM_CKE,
	//output		          		DRAM_CLK,
	//output		          		DRAM_CS_N,
	//inout 		    [15:0]		DRAM_DQ,
	//output		          		DRAM_LDQM,
	//output		          		DRAM_RAS_N,
	//output		          		DRAM_UDQM,
	//output		          		DRAM_WE_N,

	//////////// I2C for Audio and Video-In //////////
	//output		          		FPGA_I2C_SCLK,
	//inout 		          		FPGA_I2C_SDAT,

	//////////// SEG7 //////////
	output		     [6:0]		HEX0,
	output		     [6:0]		HEX1,
	output		     [6:0]		HEX2,
	output		     [6:0]		HEX3,
	//output		     [6:0]		HEX4,
	//output		     [6:0]		HEX5,

	//////////// IR //////////
	//input 		          		IRDA_RXD,
	//output		          		IRDA_TXD,

	//////////// KEY //////////
	input 		     [3:0]		KEY,

	//////////// LED //////////
	output		     [9:0]		LEDR,

	//////////// PS2 //////////
	inout 		          		PS2_CLK,
	//inout 		          		PS2_CLK2,
	inout 		          		PS2_DAT,
	//inout 		          		PS2_DAT2,

	//////////// SW //////////
	input 		     [9:0]		SW,

	//////////// Video-In //////////
	//input 		          		TD_CLK27,
	//input 		     [7:0]		TD_DATA,
	//input 		          		TD_HS,
	//output		          		TD_RESET_N,
	//input 		          		TD_VS,

	//////////// VGA //////////
	output		          		VGA_BLANK_N,
	output		     [7:0]		VGA_B,
	output		          		VGA_CLK,
	output		     [7:0]		VGA_G,
	output		          		VGA_HS,
	output		     [7:0]		VGA_R,
	output		          		VGA_SYNC_N,
	output		          		VGA_VS

	//////////// GPIO_0, GPIO_0 connect to GPIO Default //////////
	//inout 		    [35:0]		GPIO_0,

	//////////// GPIO_1, GPIO_1 connect to GPIO Default //////////
	//inout 		    [35:0]		GPIO_1

);

// Turn off all displays.
assign	HEX0		=	7'h00;
assign	HEX1		=	7'h00;
assign	HEX2		=	7'h00;
assign	HEX3		=	7'h00;

// DONE STANDARD PORT DECLARATION ABOVE
/* HANDLE SIGNALS FOR CIRCUIT */
wire clk;
wire rst;

assign clk = CLOCK_50;
assign rst = KEY[0];

wire [9:0]SW_db = SW[9:0];

//debounce_switches db(
//.clk(clk),
//.rst(rst),
//.SW(SW), 
//.SW_db(SW_db)
//);

// VGA DRIVER
wire active_pixels; // is on when we're in the active draw space
wire frame_done;
wire [9:0]x; // current x
wire [9:0]y; // current y - 10 bits = 1024 ... a little bit more than we need

/* the 3 signals to set to write to the picture */
wire [14:0] the_vga_draw_frame_write_mem_address;
wire [23:0] the_vga_draw_frame_write_mem_data;
wire the_vga_draw_frame_write_a_pixel;

/* This is the frame driver point that you can write to the draw_frame */
vga_frame_driver my_frame_driver(
	.clk(clk),
	.rst(rst),

	.active_pixels(active_pixels),
	.frame_done(frame_done),

	.x(x),
	.y(y),

	.VGA_BLANK_N(VGA_BLANK_N),
	.VGA_CLK(VGA_CLK),
	.VGA_HS(VGA_HS),
	.VGA_SYNC_N(VGA_SYNC_N),
	.VGA_VS(VGA_VS),
	.VGA_B(VGA_B),
	.VGA_G(VGA_G),
	.VGA_R(VGA_R),

	/* writes to the frame buf - you need to figure out how x and y or other details provide a translation */
	.the_vga_draw_frame_write_mem_address(the_vga_draw_frame_write_mem_address),
	.the_vga_draw_frame_write_mem_data(the_vga_draw_frame_write_mem_data),
	.the_vga_draw_frame_write_a_pixel(the_vga_draw_frame_write_a_pixel)
);

reg [15:0]i;
reg [7:0]S;
reg [7:0]NS;
parameter 
	START 			= 8'd0,
	// W2M is write to memory
	W2M_INIT 		= 8'd1,
	W2M_COND 		= 8'd2,
	W2M_INC 			= 8'd3,
	W2M_DONE 		= 8'd4,
	// The RFM = READ_FROM_MEMOERY reading cycles
	RFM_INIT_START = 8'd5,
	RFM_INIT_WAIT 	= 8'd6,
	RFM_DRAWING 	= 8'd7,
	ERROR 			= 8'hFF;

parameter MEMORY_SIZE = 16'd19200; // 160*120 // Number of memory spots ... highly reduced since memory is slow
parameter PIXEL_VIRTUAL_SIZE = 16'd4; // Pixels per spot - therefore 4x4 pixels are drawn per memory location

/* ACTUAL VGA RESOLUTION */
parameter VGA_WIDTH = 16'd640; 
parameter VGA_HEIGHT = 16'd480;

/* Our reduced RESOLUTION 160 by 120 needs a memory of 19,200 words each 24 bits wide */
parameter VIRTUAL_PIXEL_WIDTH = VGA_WIDTH/PIXEL_VIRTUAL_SIZE; // 160
parameter VIRTUAL_PIXEL_HEIGHT = VGA_HEIGHT/PIXEL_VIRTUAL_SIZE; // 120

reg key1_prev, key2_prev, key3_prev;
reg move_up, move_down, move_left, move_right, load_level_pulse;
reg draw_pending;
reg draw_start;

//new stuff for keybaord 
wire kb_up;
wire kb_down;
wire kb_left;
wire kb_right;
wire kb_enter;
wire kb_restart;
wire kb_next_level;
//restarting wires
reg restart_start;
wire restart_busy;
wire restart_done;
wire [5:0] restart_addr;
wire [2:0] restart_data;
wire restart_wren;

reg game_started;

//addsed for draw ending
reg game_complete;
reg ending_start;

wire ending_busy;

wire [14:0] ending_mem_addr;
wire [23:0] ending_mem_data;
wire ending_write_en;

wire [14:0] game_mem_addr;
wire [23:0] game_mem_data;
wire game_write_en;

wire [2:0] q_lvl1, q_lvl2, q_lvl3, q_lvl4, q_lvl5;
wire [5:0] draw_addr;
wire       drawing_active;
wire       logic_update;
wire       level_won;
//changed this part too so rgar it can store current level so when pressing n it can imcrement it
wire logic_busy;

wire [2:0] level_sel = SW_db[2:0];
reg [2:0] active_level;

wire [5:0] logic_addr;
wire [2:0] logic_data;
wire       logic_wren;
reg  [2:0] logic_q;

//keyboard stuff 
keyboard u_keyboard (
    .clk        (clk),
    .rst        (rst),
    .PS2_CLK    (PS2_CLK),
    .PS2_DAT    (PS2_DAT),
    .move_up    (kb_up),
    .move_down  (kb_down),
    .move_left  (kb_left),
    .move_right (kb_right),
    .enter      (kb_enter),
    .restart    (kb_restart),
    .next_level (kb_next_level)
);
level_restart u_restart (
    .clk       (clk),
    .rst       (rst),
    .start     (restart_start),
    .level_sel (active_level),
    .busy      (restart_busy),
    .done      (restart_done),
    .addr      (restart_addr),
    .data      (restart_data),
    .wren      (restart_wren)
);

always @(posedge clk or negedge rst) begin
    if (!rst) begin
        key1_prev <= 1'b1;
        key2_prev <= 1'b1;
        key3_prev <= 1'b1;

        load_level_pulse <= 1'b0;
        restart_start <= 1'b0;

        move_up <= 1'b0;
        move_down <= 1'b0;
        move_left <= 1'b0;
        move_right <= 1'b0;

        draw_pending <= 1'b0;
        draw_start <= 1'b0;
        game_started <= 1'b0;
        active_level <= 3'd0;
		  game_complete <= 1'b0;
		  ending_start <= 1'b0;
    end
    else begin
        key1_prev <= KEY[1];
        key2_prev <= KEY[2];
        key3_prev <= KEY[3];

        load_level_pulse <= 1'b0;
        restart_start <= 1'b0;

        move_up <= 1'b0;
        move_down <= 1'b0;
        move_left <= 1'b0;
        move_right <= 1'b0;
		  ending_start <= 1'b0;

        if (!logic_busy && !drawing_active &&
            !draw_pending && !draw_start &&
            !load_level_pulse && !logic_update &&
            !restart_busy && !restart_start &&
            !restart_done &&
            !move_up && !move_down &&
            !move_left && !move_right && !ending_busy && !ending_start) begin

            // Enter or KEY3: Load selected level
            if (kb_enter || (key3_prev && !KEY[3])) begin

					if (game_complete)
						active_level <= 3'd0;
					else
							active_level <= (level_sel <= 3'd4)
                        ? level_sel : 3'd0;

					game_complete <= 1'b0;
					game_started <= 1'b1;
					restart_start <= 1'b1;

				end

            // R: Restart current level
            else if (kb_restart && game_started) begin
                restart_start <= 1'b1;
            end

            // N or completed level: Next level
				else if (level_won && game_started &&
							!game_complete &&
							active_level == 3'd4) begin

						game_complete <= 1'b1;
						game_started <= 1'b0;
						ending_start <= 1'b1;

				end

				else if ((kb_next_level || level_won)
						&& game_started && !game_complete) begin

						if (active_level == 3'd4)
							active_level <= 3'd0;
						else
							active_level <= active_level + 3'd1;

							restart_start <= 1'b1;

				end
            // Arrow key movement
            else if (game_started) begin
                move_up <= kb_up;
                move_down <= kb_down;
                move_left <= kb_left;
                move_right <= kb_right;
            end
        end

        // Initialize game logic after restoring RAM
        if (restart_done) begin
            load_level_pulse <= 1'b1;
            draw_pending <= 1'b1;
        end

        // Request redraw after game logic finishes
        if (logic_update && game_started)
            draw_pending <= 1'b1;
        else if (draw_start)
            draw_pending <= 1'b0;

        draw_start <= game_started &&
                      draw_pending &&
                      !logic_busy &&
                      !load_level_pulse &&
                      !drawing_active &&
                      !draw_start &&
                      !restart_busy &&
                      !restart_start &&
                      !restart_done &&
							 !game_complete;
    end
end
// Give game_logic3 priority on RAM addresses while busy; otherwise use draw_addr when drawing
//changed this to incldue restart function
wire [5:0] shared_addr =
    restart_busy ? restart_addr :
    logic_busy   ? logic_addr :
                   draw_addr;

wire [5:0] lvl1_addr = (active_level == 3'd0) ? shared_addr : 6'd0;
wire [5:0] lvl2_addr = (active_level == 3'd1) ? shared_addr : 6'd0;
wire [5:0] lvl3_addr = (active_level == 3'd2) ? shared_addr : 6'd0;
wire [5:0] lvl4_addr = (active_level == 3'd3) ? shared_addr : 6'd0;
wire [5:0] lvl5_addr = (active_level == 3'd4) ? shared_addr : 6'd0;

// Only allow writes when draw_game is not actively reading
wire safe_wren =
    (restart_busy ? restart_wren : logic_wren)
    && !drawing_active;

wire [2:0] shared_data =
    restart_busy ? restart_data : logic_data;
wire lvl1_wren  = (active_level == 3'd0) && safe_wren;
wire lvl2_wren  = (active_level == 3'd1) && safe_wren;
wire lvl3_wren  = (active_level == 3'd2) && safe_wren;
wire lvl4_wren  = (active_level == 3'd3) && safe_wren;
wire lvl5_wren  = (active_level == 3'd4) && safe_wren;

always @(*) begin
    case (active_level)
        3'd0:    logic_q = q_lvl1;
        3'd1:    logic_q = q_lvl2;
        3'd2:    logic_q = q_lvl3;
        3'd3:    logic_q = q_lvl4;
        3'd4:    logic_q = q_lvl5;
        default: logic_q = q_lvl1;
    endcase
end

level1 u_level1 (
    .clock   (clk),
    .address (lvl1_addr),
    .data    (shared_data),
    .wren    (lvl1_wren),
    .q       (q_lvl1)
);

level2 u_level2 (
    .clock   (clk),
    .address (lvl2_addr),
    .data    (shared_data),
    .wren    (lvl2_wren),
    .q       (q_lvl2)
);

level3 u_level3 (
    .clock   (clk),
    .address (lvl3_addr),
    .data    (shared_data),
    .wren    (lvl3_wren),
    .q       (q_lvl3)
);

level4 u_level4 (
    .clock   (clk),
    .address (lvl4_addr),
    .data    (shared_data),
    .wren    (lvl4_wren),
    .q       (q_lvl4)
);

level5 u_level5 (
    .clock   (clk),
    .address (lvl5_addr),
    .data    (shared_data),
    .wren    (lvl5_wren),
    .q       (q_lvl5)
);

game_logic3 u_game_logic (
    .clk        (clk),
    .rst        (rst),
    .load_level (load_level_pulse),
    .move_up    (move_up),
    .move_down  (move_down),
    .move_left  (move_left),
    .move_right (move_right),
    .logic_q    (logic_q),
    .logic_addr (logic_addr),
    .logic_data (logic_data),
    .logic_wren (logic_wren),
    .logic_busy (logic_busy),
    .update     (logic_update),
    .level_won  (level_won)
);

draw_game u_game (
    .clk         (clk),
    .rst         (rst),
    .start       (draw_start),
    .level_sel   (active_level),
    .q_lvl1      (q_lvl1),
    .q_lvl2      (q_lvl2),
    .q_lvl3      (q_lvl3),
    .q_lvl4      (q_lvl4),
    .q_lvl5      (q_lvl5),
    .level_addr  (draw_addr),
    .drawing_out (drawing_active),
    .mem_addr(game_mem_addr),
	 .mem_data(game_mem_data),
	 .write_en(game_write_en)
);
draw_ending u_draw_ending (
    .clk         (clk),
    .rst         (rst),
    .start       (ending_start),
    .drawing_out (ending_busy),
    .mem_addr    (ending_mem_addr),
    .mem_data    (ending_mem_data),
    .write_en    (ending_write_en)
);

assign the_vga_draw_frame_write_mem_address =
    game_complete ? ending_mem_addr : game_mem_addr;

assign the_vga_draw_frame_write_mem_data =
    game_complete ? ending_mem_data : game_mem_data;

assign the_vga_draw_frame_write_a_pixel =
    game_complete ? ending_write_en : game_write_en;

assign LEDR[0]   = level_won;
assign LEDR[1]   = drawing_active;
assign LEDR[2]   = logic_busy;
assign LEDR[9:3] = 7'd0;

endmodule