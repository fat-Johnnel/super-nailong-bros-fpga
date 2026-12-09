module dragon_tilt #(
    parameter CLOCK_HZ = 25000000
) (
    input clk, frame_tick, miso,
    output wire sclk, mosi, cs_n,
    output wire left, right, jump,
    output reg sample_valid,
    output reg [7:0] part_id,
    output reg signed [15:0] x_mg, y_mg, z_mg
);
    initial begin
        sample_valid=0; part_id=0; x_mg=0; y_mg=0; z_mg=0;
    end
    localparam RESET=0, ID=1, FILTER=2, MEASURE=3, SAMPLE=4;
    localparam signed [15:0] TRIGGER = 300, RELEASE = 270;
    reg [2:0] operation = RESET;
    reg [23:0] delay_clocks = CLOCK_HZ/100; // Allow power-up settling.
    wire [63:0] command =
        operation == RESET   ? 64'h0a1f520000000000 :
        operation == ID      ? 64'h0b00000000000000 :
        operation == FILTER  ? 64'h0a2c130000000000 :
        operation == MEASURE ? 64'h0a2d020000000000 : 64'h0b0e000000000000;
    // FILTER sets +/-2 g, 100 Hz ODR and 25 Hz bandwidth.
    wire [6:0] length = operation == ID ? 7'd40 : operation == SAMPLE ? 7'd64 : 7'd24;
    wire busy, done;
    wire [63:0] response;
    wire request = delay_clocks == 0 && !busy && !done;
    dragon_accel_spi spi(clk,request,command,length,miso,sclk,mosi,cs_n,busy,done,response);

    wire signed [15:0] sample_x = {response[39:32], response[47:40]};
    wire signed [15:0] sample_y = {response[23:16], response[31:24]};
    wire signed [15:0] sample_z = {response[7:0], response[15:8]};
    // Check the ADXL362's redundant high sign bits before using a sample.
    wire valid_data = (sample_x[15:12] == {4{sample_x[11]}}) &&
                      (sample_y[15:12] == {4{sample_y[11]}}) &&
                      (sample_z[15:12] == {4{sample_z[11]}});
    reg move_left = 0, move_right = 0, jump_held = 0, jump_pending = 0;
    assign left = move_left;
    assign right = move_right;
    assign jump = jump_held || jump_pending;

    always @(posedge clk) begin
        sample_valid <= 0;
        if (frame_tick) jump_pending <= 0;
        if (delay_clocks != 0) delay_clocks <= delay_clocks-1'b1;
        if (done) begin
            case (operation)
                RESET: begin operation <= ID; delay_clocks <= CLOCK_HZ/1000; end
                ID: begin
                    part_id <= response[7:0];
                    if (response[23:0] == 24'had1df2) operation <= FILTER;
                    else begin operation <= RESET; delay_clocks <= CLOCK_HZ/20; end
                end
                FILTER: operation <= MEASURE;
                MEASURE: begin operation <= SAMPLE; delay_clocks <= CLOCK_HZ/16; end
                SAMPLE: begin
                    delay_clocks <= CLOCK_HZ/100;
                    if (valid_data) begin
                        sample_valid <= 1;
                        x_mg <= sample_x; y_mg <= sample_y; z_mg <= sample_z;
                        move_left <= sample_y >= TRIGGER || (move_left && sample_y >= RELEASE);
                        move_right <= sample_y <= -TRIGGER || (move_right && sample_y <= -RELEASE);
                        if (sample_x <= -TRIGGER) begin
                            jump_held <= 1;
                            if (!jump_held) jump_pending <= 1;
                        end else if (sample_x > -RELEASE)
                            jump_held <= 0;
                    end else begin
                        move_left <= 0; move_right <= 0; jump_held <= 0; jump_pending <= 0;
                    end
                end
                default: operation <= RESET;
            endcase
        end
    end
endmodule

// Mode 0, MSB first. Eight 25 MHz clocks per half period gives 1.5625 MHz.
module dragon_accel_spi (
    input clk, request,
    input [63:0] command,
    input [6:0] length,
    input miso,
    output reg sclk,
    output wire mosi,
    output reg cs_n,
    output wire busy,
    output reg done,
    output reg [63:0] response
);
    reg [63:0] outgoing = 0;
    reg [6:0] remaining = 0;
    reg [2:0] prescaler = 0;
    initial begin
        sclk=0; cs_n=1; done=0; response=0;
    end
    assign mosi=outgoing[63];
    assign busy=!cs_n;
    always @(posedge clk) begin
        done <= 0;
        if (cs_n) begin
            if (request) begin
                cs_n <= 0; prescaler <= 0; outgoing <= command;
                remaining <= length; response <= 0;
            end
        end else begin
            prescaler <= prescaler+1'b1;
            if (&prescaler) begin
                if (sclk) begin
                    sclk <= 0;
                    outgoing <= {outgoing[62:0],1'b0};
                    remaining <= remaining-1'b1;
                end else if (remaining == 0) begin
                    cs_n <= 1; done <= 1;
                end else begin
                    sclk <= 1;
                    response <= {response[62:0],miso};
                end
            end
        end
    end
endmodule

// A diagnostic frame every ten samples on the board's USB-UART at 115200 8N1.
// A5 5A, ADXL part ID, input flags (jump/right/left), then signed LE X, Y, Z.
module dragon_accel_uart (
    input clk, sample_valid,
    input [7:0] part_id,
    input [2:0] controls,
    input [15:0] x_mg, y_mg, z_mg,
    output wire tx
);
    reg [79:0] packet = 0;
    reg [9:0] shift = 10'h3ff;
    reg [3:0] sample_count = 0, bytes_left = 0, bits_left = 0;
    reg [7:0] baud_count = 0;
    assign tx = shift[0];

    always @(posedge clk) begin
        if (sample_valid) begin
            if (sample_count == 9) begin
                sample_count <= 0;
                if (bytes_left == 0 && bits_left == 0) begin
                    packet <= {z_mg,y_mg,x_mg,5'd0,controls,part_id,16'h5aa5};
                    bytes_left <= 10;
                end
            end else sample_count <= sample_count+1'b1;
        end
        if (bits_left == 0) begin
            if (bytes_left != 0) begin
                shift <= {1'b1,packet[7:0],1'b0};
                packet <= {8'b0,packet[79:8]};
                bytes_left <= bytes_left-1'b1;
                bits_left <= 10;
                baud_count <= 216;
            end
        end else if (baud_count != 0) baud_count <= baud_count-1'b1;
        else begin
            shift <= {1'b1,shift[9:1]};
            bits_left <= bits_left-1'b1;
            baud_count <= 216;
        end
    end
endmodule
