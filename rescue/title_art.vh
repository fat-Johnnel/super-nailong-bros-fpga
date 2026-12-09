// Transparent opening artwork drawn at the start of the level.
function title_text;
    input [8:0] x, y;
    input [103:0] letters;
    input [3:0] count;
    input [1:0] scale;
    integer i;
    reg [8:0] cell_x;
    reg [7:0] letter;
    begin
        title_text = 0;
        for (i=0; i<13; i=i+1) begin
            cell_x = x - (scale == 2 ? 24*i : scale == 1 ? 12*i : 8*i);
            letter = letters[8*(12-i)+:8];
            if (i < count) begin
                case (scale)
                    2: if (cell_x < 20 && y < 28) title_text = glyph(letter,cell_x[4:2],y[4:2]);
                    1: if (cell_x < 10 && y < 14) title_text = glyph(letter,cell_x[3:1],y[3:1]);
                    default: if (cell_x < 5 && y < 7) title_text = glyph(letter,cell_x[2:0],y[2:0]);
                endcase
            end
        end
    end
endfunction

function banner_shape;
    input [8:0] x,y;
    begin
        banner_shape = x >= 41 && x < 279 && y >= 36 && y < 140 &&
            (y >= 44 && y < 132 || x >= 49 && x < 271);
    end
endfunction

function [11:0] title_pixel;
    input [8:0] x,y;
    reg [8:0] crest_x, crest_y;
    reg [11:0] crest;
    reg panel_edge;
    begin
        title_pixel = 0;
        // Stepped frame with a teal face and a warm edge.
        if (banner_shape(x-9'd4,y-9'd6)) title_pixel = 12'h123;
        if (banner_shape(x,y)) begin
            panel_edge = x < 44 || x >= 276 || y < 39 || y >= 137 ||
                ((x < 52 || x >= 268) && (y < 47 || y >= 129));
            title_pixel = panel_edge ? 12'hda5 : 12'h156;
            if ((x >= 54 && x < 266) && (y == 43 || y == 132)) title_pixel = 12'h478;
        end
        if (title_text(x-9'd131,y-9'd50,"SUPER        ",5,1))
            title_pixel = 12'hbfe;
        if (title_text(x-9'd80,y-9'd75,"NAILONG      ",7,2))
            title_pixel = 12'h123;
        if (title_text(x-9'd77,y-9'd72,"NAILONG      ",7,2))
            title_pixel = y < 84 ? 12'hffe : 12'hfe7;
        if (title_text(x-9'd137,y-9'd112,"BROS         ",4,1))
            title_pixel = 12'hbfe;
        if ((y == 119 || y == 120) && ((x >= 77 && x < 125) || (x >= 192 && x < 243)))
            title_pixel = 12'h8bb;
        if (y >= 146 && y < 159 && x >= 99 && x < 221) begin
            title_pixel = y == 146 || y == 158 ? 12'h79a : 12'h134;
            if (title_text(x-9'd110,y-9'd149,"MOVE TO START",13,0))
                title_pixel = 12'hfff;
        end

        // The oversized cover mascot is a separate drawing from the playable egg.
        crest_x = x-9'd247;
        crest_y = y-9'd144;
        crest = power_dragon_pixel(crest_x[5:1],crest_y[5:1],3'd0);
        if (crest_x < 48 && crest_y < 64 && crest != 0) title_pixel = crest;
    end
endfunction
