module dragon_controls (
    input clk, input ps2_clk, ps2_data,
    output reg [6:0] keys
);
    initial begin
        keys = 0;
    end
    // {R, Enter, B, A, down, right, left}. The board's USB host emits PS/2 set 2.
    reg [7:0] clock_filter = 8'hff;
    (* ASYNC_REG = "TRUE" *) reg [1:0] data_sync = 2'b11;
    reg filtered = 1;
    reg [3:0] count = 0;
    reg [18:0] timeout = 0;
    reg [8:0] packet = 0;
    reg extended = 0, release_key = 0;

    always @(posedge clk) begin
        clock_filter <= {clock_filter[6:0], ps2_clk};
        data_sync <= {data_sync[0], ps2_data};
        if (&clock_filter) filtered <= 1;
        if (!(|clock_filter) && filtered) begin
            filtered <= 0;
            timeout <= 0;
            if (count == 0) begin
                if (!data_sync[1]) count <= 1;
            end else if (count < 10) begin
                packet <= {data_sync[1], packet[8:1]};
                count <= count + 1'b1;
            end else begin
                count <= 0;
                if (data_sync[1] && (^packet)) begin
                    case (packet[7:0])
                        8'he0: extended <= 1;
                        8'hf0: release_key <= 1;
                        default: begin
                            case ({extended, packet[7:0]})
                                9'h16b: keys[0] <= !release_key;
                                9'h174: keys[1] <= !release_key;
                                9'h172: keys[2] <= !release_key;
                                9'h01c: keys[3] <= !release_key;
                                9'h032: keys[4] <= !release_key;
                                9'h05a: keys[5] <= !release_key;
                                9'h02d: keys[6] <= !release_key;
                                default: if (packet[7:0] == 8'haa) keys <= 0;
                            endcase
                            extended <= 0;
                            release_key <= 0;
                        end
                    endcase
                end else begin
                    extended <= 0;
                    release_key <= 0;
                end
            end
        end else if (count != 0 || extended || release_key) begin
            timeout <= timeout + 1'b1;
            if (&timeout) begin
                count <= 0;
                extended <= 0;
                release_key <= 0;
            end
        end
    end
endmodule
