// Original pixel interpretations of the supplied character references.
// One octal digit per logical pixel. Zero is transparent.
function [11:0] rescue_pixel;
    input [2:0] actor;
    input [4:0] x, y;
    reg [95:0] pixels;
    reg [2:0] index;
    begin
        pixels = 0;
        case (actor)
            3'd0: begin // FUDUDU
                case (y)
                    5'd0: pixels = 96'o00001110010000000000000000000000;
                    5'd1: pixels = 96'o00012210121000000000000000000000;
                    5'd2: pixels = 96'o00012211221000000000000000000000;
                    5'd3: pixels = 96'o00012211210000000000000000000000;
                    5'd4: pixels = 96'o00012212210000000000000000000000;
                    5'd5: pixels = 96'o00012222210000000000000000000000;
                    5'd6: pixels = 96'o01124422221000000000000000000000;
                    5'd7: pixels = 96'o15526422222100000000000000000000;
                    5'd8: pixels = 96'o55522222222100000000000000000000;
                    5'd9: pixels = 96'o05522233332210000000000000000000;
                    5'd10: pixels = 96'o01222333333211000000000000000000;
                    5'd11: pixels = 96'o01222333333211000000000000000000;
                    5'd12: pixels = 96'o01122277732110000000000000000000;
                    5'd13: pixels = 96'o00111111111100000000000000000000;
                    default: pixels = 0;
                endcase
            end
            3'd1: begin // WORKER
                case (y)
                    5'd0: pixels = 96'o00000000000000000000000000000000;
                    5'd1: pixels = 96'o00002222220000000000000000000000;
                    5'd2: pixels = 96'o00025222252000000000000000000000;
                    5'd3: pixels = 96'o00554555545500000000000000000000;
                    5'd4: pixels = 96'o01546455464510000000000000000000;
                    5'd5: pixels = 96'o01546455464510000000000000000000;
                    5'd6: pixels = 96'o01554555545510000000000000000000;
                    5'd7: pixels = 96'o01125211252110000000000000000000;
                    5'd8: pixels = 96'o01122333322110000000000000000000;
                    5'd9: pixels = 96'o00133333333100000000000000000000;
                    5'd10: pixels = 96'o00133377333100000000000000000000;
                    5'd11: pixels = 96'o00033333333000000000000000000000;
                    5'd12: pixels = 96'o00011111111000000000000000000000;
                    5'd13: pixels = 96'o00011100111000000000000000000000;
                    default: pixels = 0;
                endcase
            end
            3'd2: begin // BUCKET
                case (y)
                    5'd0: pixels = 96'o01111111111110000000000000000000;
                    5'd1: pixels = 96'o11333333333311000000000000000000;
                    5'd2: pixels = 96'o11333333333311000000000000000000;
                    5'd3: pixels = 96'o01222222422210000000000000000000;
                    5'd4: pixels = 96'o01255224422210000000000000000000;
                    5'd5: pixels = 96'o01255244222110000000000000000000;
                    5'd6: pixels = 96'o01155442222100000000000000000000;
                    5'd7: pixels = 96'o00122422222100000000000000000000;
                    5'd8: pixels = 96'o00111111111100000000000000000000;
                    default: pixels = 0;
                endcase
            end
            3'd5: begin // BEAN
                case (y)
                    5'd0: pixels = 96'o00000000000000000000000000000000;
                    5'd1: pixels = 96'o00000000000000000000000000000000;
                    5'd2: pixels = 96'o00000000011110000000000000000000;
                    5'd3: pixels = 96'o00000000112221000000000000000000;
                    5'd4: pixels = 96'o00000000124422100000000000000000;
                    5'd5: pixels = 96'o00000000124422100000000000000000;
                    5'd6: pixels = 96'o00000000144222100000000000000000;
                    5'd7: pixels = 96'o00011101244222100000000000000000;
                    5'd8: pixels = 96'o01122214442221100000000000000000;
                    5'd9: pixels = 96'o01244444422211000000000000000000;
                    5'd10: pixels = 96'o01224442222110000000000000000000;
                    5'd11: pixels = 96'o01222222221100000000000000000000;
                    5'd12: pixels = 96'o00112222111000000000000000000000;
                    5'd13: pixels = 96'o00001111000000000000000000000000;
                    5'd14: pixels = 96'o00000000000000000000000000000000;
                    5'd15: pixels = 96'o00000000000000000000000000000000;
                    default: pixels = 0;
                endcase
            end
            3'd6: begin // MILK
                case (y)
                    5'd0: pixels = 96'o00001444410000000000000000000000;
                    5'd1: pixels = 96'o00001444410000000000000000000000;
                    5'd2: pixels = 96'o00001333310000000000000000000000;
                    5'd3: pixels = 96'o00001333310000000000000000000000;
                    5'd4: pixels = 96'o00011333310000000000000000000000;
                    5'd5: pixels = 96'o00111111111000000000000000000000;
                    5'd6: pixels = 96'o00127222222100000000000000000000;
                    5'd7: pixels = 96'o00127222222100000000000000000000;
                    5'd8: pixels = 96'o00127222222100000000000000000000;
                    5'd9: pixels = 96'o00127655562100000000000000000000;
                    5'd10: pixels = 96'o00127666662100000000000000000000;
                    5'd11: pixels = 96'o00127222222100000000000000000000;
                    5'd12: pixels = 96'o00122222222100000000000000000000;
                    5'd13: pixels = 96'o00111111111000000000000000000000;
                    default: pixels = 0;
                endcase
            end
            3'd7: begin // BLUE_BUBBLE
                case (y)
                    5'd0: pixels = 96'o00000000000000000000000000000000;
                    5'd1: pixels = 96'o00001122110000000000000000000000;
                    5'd2: pixels = 96'o00013333221000000000000000000000;
                    5'd3: pixels = 96'o00174733322100000000000000000000;
                    5'd4: pixels = 96'o01277733332210000000000000000000;
                    5'd5: pixels = 96'o01377733332210000000000000000000;
                    5'd6: pixels = 96'o01333333332210000000000000000000;
                    5'd7: pixels = 96'o01233333332210000000000000000000;
                    5'd8: pixels = 96'o01233333322210000000000000000000;
                    5'd9: pixels = 96'o01122332266110000000000000000000;
                    5'd10: pixels = 96'o00112222221100000000000000000000;
                    5'd11: pixels = 96'o00011222211000000000000000000000;
                    5'd12: pixels = 96'o00001111110000000000000000000000;
                    5'd13: pixels = 96'o00000000000000000000000000000000;
                    default: pixels = 0;
                endcase
            end
        endcase
        index = pixels[3*{1'b0,~x}+:3];
        case ({actor,index})
            6'd1: rescue_pixel = 12'h643;
            6'd2: rescue_pixel = 12'hfc5;
            6'd3: rescue_pixel = 12'hea3;
            6'd4: rescue_pixel = 12'hfee;
            6'd5: rescue_pixel = 12'ha42;
            6'd6: rescue_pixel = 12'h221;
            6'd7: rescue_pixel = 12'hfd8;
            6'd9: rescue_pixel = 12'h322;
            6'd10: rescue_pixel = 12'hfd5;
            6'd11: rescue_pixel = 12'h268;
            6'd12: rescue_pixel = 12'hfee;
            6'd13: rescue_pixel = 12'h98a;
            6'd14: rescue_pixel = 12'h342;
            6'd15: rescue_pixel = 12'h8bc;
            6'd17: rescue_pixel = 12'h135;
            6'd18: rescue_pixel = 12'h27b;
            6'd19: rescue_pixel = 12'h5ad;
            6'd20: rescue_pixel = 12'hdfd;
            6'd21: rescue_pixel = 12'h168;
            6'd22: rescue_pixel = 12'h146;
            6'd23: rescue_pixel = 12'h8ce;
            6'd41: rescue_pixel = 12'ha62;
            6'd42: rescue_pixel = 12'hfc3;
            6'd43: rescue_pixel = 12'heb3;
            6'd44: rescue_pixel = 12'hffc;
            6'd45: rescue_pixel = 12'hd82;
            6'd46: rescue_pixel = 12'h851;
            6'd47: rescue_pixel = 12'hfe7;
            6'd49: rescue_pixel = 12'h467;
            6'd50: rescue_pixel = 12'hffe;
            6'd51: rescue_pixel = 12'hcfb;
            6'd52: rescue_pixel = 12'h5ac;
            6'd53: rescue_pixel = 12'hf9a;
            6'd54: rescue_pixel = 12'hacf;
            6'd55: rescue_pixel = 12'hfff;
            6'd57: rescue_pixel = 12'h268;
            6'd58: rescue_pixel = 12'h5bd;
            6'd59: rescue_pixel = 12'h8de;
            6'd60: rescue_pixel = 12'heff;
            6'd61: rescue_pixel = 12'h37b;
            6'd62: rescue_pixel = 12'hacf;
            6'd63: rescue_pixel = 12'hbff;
            default: rescue_pixel = 0;
        endcase
    end
endfunction


// Wide, open-armed milk dragon from the third pose in the character sheet.
function [11:0] power_dragon_pixel;
    input [4:0] x, y;
    reg [71:0] pixels;
    begin
        case (y)
            5'd0: pixels = 72'o000000000000000000000000;
            5'd1: pixels = 72'o000000000000000000000000;
            5'd2: pixels = 72'o000000000011111100000000;
            5'd3: pixels = 72'o000000000112222210000000;
            5'd4: pixels = 72'o000000001222222221000000;
            5'd5: pixels = 72'o000000012234422343000000;
            5'd6: pixels = 72'o000000012345532355100600;
            5'd7: pixels = 72'o000000012345532344101660;
            5'd8: pixels = 72'o000000122234422232106661;
            5'd9: pixels = 72'o000000122222222222106661;
            5'd10: pixels = 72'o000001122221111112001610;
            5'd11: pixels = 72'o000011222221111121001210;
            5'd12: pixels = 72'o000112222222777721012210;
            5'd13: pixels = 72'o000122222233377221122200;
            5'd14: pixels = 72'o001122223333333322222100;
            5'd15: pixels = 72'o001222233333333332221000;
            5'd16: pixels = 72'o001222233333333332210000;
            5'd17: pixels = 72'o000222332663333333100000;
            5'd18: pixels = 72'o000222222666333333100000;
            5'd19: pixels = 72'o000022222666333333100000;
            5'd20: pixels = 72'o000002222663333333100000;
            5'd21: pixels = 72'o000011333333333333210000;
            5'd22: pixels = 72'o000112233333333332221000;
            5'd23: pixels = 72'o000112233333333332221000;
            5'd24: pixels = 72'o000122223333333322222100;
            5'd25: pixels = 72'o000122221133331112222100;
            5'd26: pixels = 72'o000122210000000122221000;
            5'd27: pixels = 72'o000012100000001122210000;
            5'd28: pixels = 72'o000122100000001122211000;
            5'd29: pixels = 72'o001222210000001112221110;
            5'd30: pixels = 72'o016666610000001166666611;
            5'd31: pixels = 72'o011111110000000111111111;
        endcase
        case (pixels[3*(5'd23-x)+:3])
            3'd1: power_dragon_pixel = 12'h643;
            3'd2: power_dragon_pixel = 12'hfc5;
            3'd3: power_dragon_pixel = 12'hfea;
            3'd4: power_dragon_pixel = 12'h893;
            3'd5: power_dragon_pixel = 12'h121;
            3'd6: power_dragon_pixel = 12'ha73;
            3'd7: power_dragon_pixel = 12'hf76;
            default: power_dragon_pixel = 0;
        endcase
    end
endfunction


// Draw a defeated enemy independently of the collision sprite.
function [11:0] defeat_pixel;
    input [4:0] x, y, age;
    input bubble, worker, bucket;
    reg [4:0] drift, rise_sample;
    reg [11:0] sprite;
    reg rim, interior;
    begin
        defeat_pixel = 0;
        drift = 0;
        sprite = 0;
        rise_sample = 0;
        rim = 0;
        interior = 0;
        if (bubble) begin
            if (age <= 20) begin
                if (x >= 3 && x < 17 && y >= (bucket ? 6 : 3) && y < 17) begin
                    sprite = rescue_pixel(bucket ? 3'd2 : worker ? 3'd1 : 3'd0,
                                          x-5'd3,y-(bucket ? 5'd6 : 5'd3));
                    defeat_pixel = sprite;
                end
                rim = (x >= 4 && x < 16) || (y >= 4 && y < 16);
                interior = x >= 2 && x < 18 && y >= 2 && y < 18 &&
                           ((x >= 5 && x < 15) || (y >= 5 && y < 15));
                if (rim && !interior) defeat_pixel = x < 6 && y < 9 ? 12'heff : 12'h6ed;
                if (y == 4 && (x == 5 || x == 6)) defeat_pixel = 12'hfff;
            end else begin
                drift = (age-5'd21)>>1;
                if (((x == 5-drift || x == 14+drift) && (y == 5 || y == 13)) ||
                    ((x == 9 || x == 10) && (y == 2 || y == 17)))
                    defeat_pixel = age < 25 ? 12'hdff : 12'h8dd;
            end
        end else if (age <= 13) begin
            if (x >= 3 && x < 17 && y >= (age < 4 ? 13 : 16)) begin
                rise_sample = age < 4 ? (y-5'd13)<<1 : ((y-5'd16)<<2)+5'd1;
                defeat_pixel = rescue_pixel(3'd0,x-5'd3,rise_sample);
            end
        end else begin
            drift = age-5'd14;
            if (((x == 5-drift || x == 14+drift) && y == 18-drift) ||
                ((x == 9 || x == 10) && y == 16-drift))
                defeat_pixel = age < 17 ? 12'hfd6 : 12'hd96;
        end
    end
endfunction
