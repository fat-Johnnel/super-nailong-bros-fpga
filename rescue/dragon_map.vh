localparam FLOOR = 208;
// Keep the original level at x=0 and prepend one screen for the opening.
localparam signed [11:0] INTRO_CAMERA = -12'sd320, INTRO_SPAWN = -12'sd288;
localparam EMPTY = 0, SOIL = 1, BRICK = 2, BOX = 3, USED = 4, PIPE = 5, STONE = 6;
localparam RED_BOX = 7, BLUE_BOX = 8, BEAN_BOX = 9;
localparam RESCUE_STATION_X = 1664, GOAL_X = 1696;
localparam BLOCKS = 10, COINS = 16, ENEMIES = 5;
localparam [4:0] SQUASH_FRAMES = 18, BUBBLE_FRAMES = 28;

function [15:0] block_at;
    input stage;
    input [3:0] index;
    reg [6:0] col;
    reg [3:0] row;
    reg [2:0] kind;
    begin
        row = 10;
        case (index)
            0: begin col = 6; kind = 2; end
            1: begin col = 7; kind = 1; end
            2: begin col = 8; kind = 0; end
            3: begin col = stage ? 15 : 19; kind = 3; end
            4: begin col = stage ? 16 : 20; kind = 0; end
            5: begin col = stage ? 36 : 34; kind = 1; row = 9; end
            6: begin col = stage ? 37 : 35; kind = 0; row = 9; end
            7: begin col = stage ? 60 : 56; kind = 2; end
            8: begin col = stage ? 61 : 57; kind = 1; end
            9: begin col = stage ? 85 : 87; kind = 3; end
            default: begin col = 127; kind = 0; end
        endcase
        block_at = {2'b0, col, row, kind};
    end
endfunction

function [3:0] tile_at;
    input [6:0] col;
    input [3:0] row;
    input stage, cellar;
    input [BLOCKS-1:0] spent;
    integer i;
    reg [15:0] entry;
    reg pit;
    begin
        tile_at = EMPTY;
        pit = stage ? ((col >= 21 && col <= 22) || (col >= 48 && col <= 50) ||
                       (col >= 73 && col <= 75))
                    : ((col >= 25 && col <= 26) || (col >= 44 && col <= 46) ||
                       (col >= 68 && col <= 69) || (col >= 92 && col <= 93));
        if (col >= 112) tile_at = STONE;
        if (cellar) begin
            if (row >= 13 || row < 3) tile_at = STONE;
            if (col >= 17 && col <= 18 && row >= 11) tile_at = PIPE;
            if (((col >= 5 && col <= 6) || (col >= 11 && col <= 12)) && row == 11)
                tile_at = STONE;
        end else begin
            if (row >= 13 && !pit) tile_at = SOIL;
            if (((col >= 12 && col <= 13 && row >= 11) ||
                 (col >= 38 && col <= 39 && row >= 12) ||
                 (col >= 63 && col <= 64 && row >= 10) ||
                 (col >= 80 && col <= 81 && row >= 12)) && row <= 12)
                tile_at = PIPE;
            if ((col == 32 && row == 12) || (col == 52 && row == 12) ||
                (col >= 96 && col <= 98 && row == 12) ||
                (col >= 97 && col <= 99 && row == 11) ||
                (col >= 98 && col <= 100 && row == 10) ||
                (col >= 99 && col <= 100 && row == 9))
                tile_at = STONE;
            for (i = 0; i < BLOCKS; i = i + 1) begin
                entry = block_at(stage, i);
                if (col == entry[13:7] && row == entry[6:3])
                    case (entry[2:0])
                        0: tile_at = spent[i] ? EMPTY : BRICK;
                        1: tile_at = spent[i] ? USED : BEAN_BOX;
                        2: tile_at = spent[i] ? USED : RED_BOX;
                        3: tile_at = spent[i] ? USED : BLUE_BOX;
                        default: tile_at = EMPTY;
                    endcase
            end
        end
    end
endfunction

function [15:0] coin_at;
    input cellar, stage;
    input [3:0] index;
    reg [7:0] col, row8;
    begin
        if (cellar) begin
            col = 2 + index;
            row8 = (index == 3 || index == 4 || index == 9 || index == 10) ? 10 : 12;
        end else begin
            row8 = 10;
            case (index)
                0: col = 10; 1: col = 11; 2: col = 17; 3: col = 23;
                4: col = 24; 5: col = 27; 6: col = 30; 7: col = 40;
                8: col = 41; 9: col = 47; 10: col = 54; 11: col = 59;
                12: col = 65; 13: col = 76; 14: col = 84; 15: col = 103;
                default: col = 127;
            endcase
            if (stage) col = col + 1'b1;
            if (index == 2 || index == 6 || index == 9 || index == 11 || index == 14)
                row8 = 12;
        end
        coin_at = {col, row8};
    end
endfunction

function [7:0] enemy_home;
    input [2:0] index;
    begin
        case (index)
            0: enemy_home = 10;
            1: enemy_home = 17;
            2: enemy_home = 29;
            3: enemy_home = 42;
            4: enemy_home = 84;
            default: enemy_home = 10;
        endcase
    end
endfunction
