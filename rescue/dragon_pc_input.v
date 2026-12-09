// The PC sends 10xxxxxx frames at 115200 8N1.
// Payload order from bit 0: left, right, down, jump, restart, attack.
// Replies: input echo, E0..E3 (quiet/BGM/clear/death), D0..DF (enemy defeat count).
module dragon_pc_input (
    input clk, frame_tick, rx,
    input [1:0] audio_state,
    input [3:0] enemy_audio_count,
    output wire tx,
    output wire [5:0] keys
);
    localparam IDLE=0, START=1, DATA=2, STOP=3;
    localparam [7:0] BIT_TICKS=216, HALF_BIT=107; // 25 MHz / 115200.
    localparam [22:0] TIMEOUT=23'd6250000; // 250 ms.
    (* ASYNC_REG = "TRUE" *) reg [1:0] rx_sync=2'b11;
    reg [1:0] state=IDLE;
    reg [7:0] ticks=0, incoming=0;
    reg [2:0] index=0;
    reg [5:0] held=0;
    reg [2:0] pending=0;
    reg [22:0] alive=0;
    reg [29:0] outgoing={30{1'b1}};
    reg [4:0] send_bits=0;
    reg [7:0] send_ticks=0;

    assign keys={held[5:3] | pending,held[2:0]};
    assign tx=outgoing[0];

    always @(posedge clk) begin
        rx_sync <= {rx_sync[0],rx};
        if (frame_tick) pending <= 0;
        if (alive != 0) begin
            alive <= alive-1'b1;
            if (alive == 1) begin held <= 0; pending <= 0; end
        end

        if (send_bits != 0) begin
            if (send_ticks != 0) send_ticks <= send_ticks-1'b1;
            else begin
                outgoing <= {1'b1,outgoing[29:1]};
                send_ticks <= BIT_TICKS;
                send_bits <= send_bits-1'b1;
            end
        end

        if (state == IDLE) begin
            if (!rx_sync[1]) begin
                state <= START;
                ticks <= HALF_BIT;
            end
        end else if (ticks != 0) ticks <= ticks-1'b1;
        else begin
            ticks <= BIT_TICKS;
            case (state)
                START: begin
                    state <= rx_sync[1] ? IDLE : DATA;
                    index <= 0;
                end
                DATA: begin
                    incoming <= {rx_sync[1],incoming[7:1]};
                    if (index == 7) state <= STOP;
                    else index <= index+1'b1;
                end
                STOP: begin
                    state <= IDLE;
                    if (rx_sync[1] && incoming[7:6] == 2'b10) begin
                        held <= incoming[5:0];
                        alive <= TIMEOUT;
                        pending <= (frame_tick ? 3'b000 : pending) |
                            (incoming[5:3] & ~held[5:3]);
                        if (send_bits == 0) begin
                            outgoing <= {1'b1,4'hd,enemy_audio_count,1'b0,
                                         1'b1,6'b111000,audio_state,1'b0,1'b1,incoming,1'b0};
                            send_bits <= 30;
                            send_ticks <= BIT_TICKS;
                        end
                    end
                end
                default: state <= IDLE;
            endcase
        end
    end
endmodule
