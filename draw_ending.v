
module draw_ending (
    input wire clk,
    input wire rst,
    input wire start,

    output wire drawing_out,
    output wire [14:0] mem_addr,
    output wire [23:0] mem_data,
    output wire write_en
);

    reg [14:0] pixel_addr;
    reg drawing;

    reg [14:0] addr_d1;
    reg drawing_d1;

    wire [23:0] pixel_color;

    ending u_ending (
        .clock   (clk),
        .address (pixel_addr),
        .q       (pixel_color)
    );

    assign drawing_out = drawing || drawing_d1;

    assign mem_addr = addr_d1;
    assign mem_data = pixel_color;
    assign write_en = drawing_d1;

    always @(posedge clk or negedge rst) begin
        if (!rst) begin
            pixel_addr <= 15'd0;
            drawing <= 1'b0;
            addr_d1 <= 15'd0;
            drawing_d1 <= 1'b0;
        end
        else begin

            addr_d1 <= pixel_addr;
            drawing_d1 <= drawing;

            if (!drawing) begin
                if (start) begin
                    pixel_addr <= 15'd0;
                    drawing <= 1'b1;
                end
            end
            else begin
                if (pixel_addr == 15'd19199) begin
                    drawing <= 1'b0;
                end
                else begin
                    pixel_addr <= pixel_addr + 15'd1;
                end
            end
        end
    end

endmodule
