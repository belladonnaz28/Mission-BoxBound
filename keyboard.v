//PS2_CLK and PS2_DAT are the keyboard calls
//this module will decode the letters pressed on keybooard 
//then go back to game logic to update player and boxes
//then to draw game for VGA display

module keyboard (
    input wire clk,
    input wire rst,
    input wire PS2_CLK,
    input wire PS2_DAT,

    output reg move_up,
    output reg move_down,
    output reg move_left,
    output reg move_right,
    output reg enter,
	 output reg restart,
	 output reg next_level
);

    reg [2:0] ps2_clk_sync;
    reg [1:0] ps2_data_sync;

    reg [3:0] bit_count;
    reg [7:0] scan_code;
    reg release_code;
    reg extended_code;
    reg parity_bit;

    wire falling_edge;

    assign falling_edge =
        ps2_clk_sync[2] && !ps2_clk_sync[1];

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            ps2_clk_sync <= 3'b111;
            ps2_data_sync <= 2'b11;
				
        end else begin
            ps2_clk_sync <=
                {ps2_clk_sync[1:0], PS2_CLK};

            ps2_data_sync <=
                {ps2_data_sync[0], PS2_DAT};
        end
    end

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            bit_count <= 0;
            scan_code <= 0;
            release_code <= 0;
            extended_code <= 0;
            parity_bit <= 0;

            move_up <= 0;
            move_down <= 0;
            move_left <= 0;
            move_right <= 0;
            enter <= 0;
				restart <= 0;
				next_level <= 0;

        end else begin

            move_up <= 0;
            move_down <= 0;
            move_left <= 0;
            move_right <= 0;
            enter <= 0;
				restart <= 0;
				next_level <= 0;

            if (falling_edge) begin

                case (bit_count)

                    0: begin
                        if (!ps2_data_sync[1])
                            bit_count <= 1;
                    end

                    1, 2, 3, 4, 5, 6, 7, 8: begin
                        scan_code[bit_count - 1]
                            <= ps2_data_sync[1];

                        bit_count <= bit_count + 1;
                    end

                    9: begin
                        parity_bit <= ps2_data_sync[1];
                        bit_count <= 10;
                    end

                    10: begin
                        bit_count <= 0;

                        if (ps2_data_sync[1] &&
                            (^{scan_code, parity_bit})) begin

                            if (scan_code == 8'hE0)
                                extended_code <= 1;

                            else if (scan_code == 8'hF0)
                                release_code <= 1;

                            else begin

                                if (!release_code) begin

                                    if (extended_code) begin
                                        case (scan_code)
                                            8'h75: move_up <= 1;
                                            8'h72: move_down <= 1;
                                            8'h6B: move_left <= 1;
                                            8'h74: move_right <= 1;
                                        endcase
                                    end

                                    if (scan_code == 8'h5A)
													enter <= 1;

												if (!extended_code) begin
													if (scan_code == 8'h2D)//r for restart level
														restart <= 1;

													if (scan_code == 8'h31)//n for next level (will be just for demo)
														next_level <= 1;
												end

                                end

                                release_code <= 0;
                                extended_code <= 0;

                            end
                        end else begin
                            release_code <= 0;
                            extended_code <= 0;
                        end
                    end

                    default: bit_count <= 0;

                endcase
            end
        end
    end

endmodule