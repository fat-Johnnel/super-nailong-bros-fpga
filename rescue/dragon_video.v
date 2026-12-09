module dragon_video (
    input clk,
    output wire frame_tick,
    input signed [11:0] player_x, camera,
    input [10:0] item_x,
    input [8:0] feet, item_y,
    input [5:0] height,
    input facing_left, grounded, braking,
    input [1:0] form,
    input [2:0] status,
    input [6:0] rescue_frame, death_frame,
    input [2:0] stride,
    input rising, landing, bubble_blowing,
    input [6:0] invincible,
    input cellar,
    input [23:0] score,
    input [7:0] coins,
    input [11:0] time_left,
    input [3:0] lives,
    input [9:0] spent,
    input [15:0] collected,
    input [3:0] bump_id, bump_age,
    input [2:0] item,
    input [54:0] enemy_positions,
    input [9:0] enemy_states,
    input [29:0] enemy_drops,
    input [34:0] enemy_defeats,
    input [21:0] fire_positions,
    input [17:0] fire_heights,
    input [1:0] fire_live,
    output reg [11:0] rgb,
    output reg hs, vs
);
    initial begin
        rgb = 0;
        hs = 1;
        vs = 1;
    end
    `include "dragon_map.vh"
    `include "dragon_art.vh"
    `include "stage2_art.vh"
    `include "rescue_art.vh"
    `include "dounai_art.vh"
    `include "ending_art.vh"
    `include "title_art.vh"

    // 25 MHz, VGA 640x480. Repeat each logical pixel in both axes.
    reg [9:0] h = 0, v = 0;
    assign frame_tick = h == 0 && v == 480;
    wire [8:0] x = h[9:1], y = v[9:1];
    wire signed [11:0] world_x = camera + $signed({3'b0,x});
    wire intro = world_x < 0;
    wire [6:0] col = world_x[10:4];
    wire [3:0] row = y[7:4];
    wire [3:0] tx = world_x[3:0], ty = y[3:0];
    wire [8:0] head = feet-height;
    wire [11:0] dx = world_x-player_x;
    wire [11:0] power_dx = dx+12'd4;
    wire [8:0] dy = y-head;
    wire [5:0] sprite_y_next = {dy[4:0],v[0]};
    // Sample the lower pixel of each pair when crouching so the sole stays on the floor.
    wire [5:0] stage2_y = height == 32 ? sprite_y_next : {sprite_y_next[4:0],1'b1};
    wire [2:0] stage2_pose = !grounded ? (rising ? 3'd5 : 3'd6) :
                            height != 32 || landing || braking ? 3'd7 : stride;
    wire ending_laugh = (status == 4 || status == 3) && rescue_frame >= 84;
    wire [11:0] ending_dounai_dx = world_x-(RESCUE_STATION_X+12'd41);
    wire ending_on_dounai = ending_dounai_dx < 24;
    wire [8:0] ending_y = y-(FLOOR-9'd32);
    wire [1:0] ending_actor = ending_on_dounai ? 2'd3 : form;
    // Frame 84 is the first laugh. Doubao leans four frames ahead of the player.
    wire [4:0] laugh_beat = rescue_frame[4:0]-5'd20+(ending_on_dounai ? 5'd4 : 5'd0);
    wire [1:0] laugh_pose = laugh_beat[4:3] == 3 ? 2'd1 : laugh_beat[4:3];
    wire [10:0] ix = world_x-item_x;
    wire [8:0] iy = y-item_y;
    wire [15:0] bumped = block_at(1'b0,bump_id);
    wire [2:0] hop = bump_age >= 5 ? 8-bump_age : bump_age;
    wire [8:0] bumped_top = {1'b0,bumped[6:3],4'b0}-{6'b0,hop};
    wire [8:0] bumped_local_y = y-bumped_top;
    wire bump_here = !intro && !cellar && bump_age != 0 && col == bumped[13:7] &&
        (bumped[2:0] != 0 || !spent[bump_id]);

    reg [3:0] tile_next;
    reg [3:0] tile_y_next;
    reg coin_next, fire_next, enemy_next, turtle_next, shell_next;
    reg [3:0] enemy_local_x;
    reg [8:0] enemy_local_y;
    reg [15:0] coin_cell;
    reg [10:0] ex, enemy_dx, fx;
    reg [1:0] estate;
    reg [8:0] fy, enemy_feet, enemy_top;
    reg defeat_next, defeat_worker_next;
    reg [6:0] animation, defeat_data_next;
    reg [10:0] effect_x;
    reg [8:0] effect_y;
    reg [4:0] defeat_x_next, defeat_y_next;
    integer i;
    always @* begin
        tile_next = intro ? (y >= FLOOR ? SOIL : EMPTY) : tile_at(col,row,1'b0,cellar,spent);
        tile_y_next = ty;
        if (bump_here && row == bumped[6:3]) tile_next = EMPTY;
        if (bump_here && bumped_local_y < 16) begin
            tile_next = bumped[2:0] == 0 ? BRICK : spent[bump_id] ? USED :
                        bumped[2:0] == 2 ? RED_BOX : bumped[2:0] == 3 ? BLUE_BOX : BEAN_BOX;
            tile_y_next = bumped_local_y[3:0];
        end
        coin_next=0;
        for (i=0; i<COINS; i=i+1) begin
            coin_cell = coin_at(cellar,1'b0,i);
            if (!intro && !collected[i] && {1'b0,col} == coin_cell[15:8] && {4'b0,row} == coin_cell[7:0])
                coin_next=1;
        end
        enemy_next=0; turtle_next=0; shell_next=0; enemy_local_x=0; enemy_local_y=0;
        defeat_next=0; defeat_worker_next=0; defeat_data_next=0;
        defeat_x_next=0; defeat_y_next=0;
        for (i=0; i<ENEMIES; i=i+1) begin
            ex = enemy_positions[i*11+:11];
            estate = enemy_states[i*2+:2];
            enemy_dx = world_x-ex;
            enemy_feet = FLOOR+{3'b0,enemy_drops[i*6+:6]};
            enemy_top = enemy_feet-(estate == 1 ? 9'd14 : 9'd9);
            if (!intro && !cellar && estate != 0 && enemy_dx < 14 && y < enemy_feet && y >= enemy_top) begin
                enemy_next=1; turtle_next=i[0]; shell_next=estate != 1;
                enemy_local_x=enemy_dx[3:0];
                enemy_local_y=y-enemy_top;
            end
            animation = enemy_defeats[i*7+:7];
            effect_x = enemy_dx+11'd3;
            effect_y = y-(animation[6] ? 9'd191-{4'b0,animation[4:0]} : 9'd188);
            if (!intro && !cellar && animation[4:0] != 0 && effect_x < 20 && effect_y < 20) begin
                defeat_next=1; defeat_worker_next=i[0]; defeat_data_next=animation;
                defeat_x_next=effect_x[4:0]; defeat_y_next=effect_y[4:0];
            end
        end
        fire_next=0;
        for (i=0; i<2; i=i+1) begin
            fx=fire_positions[i*11+:11]; fy=fire_heights[i*9+:9];
            if (!intro && fire_live[i] && world_x-fx < 6 && y-fy < 5 &&
                (world_x != fx || (y != fy && y != fy+9'd4))) fire_next=1;
        end
    end

    reg [8:0] sx = 0, sy = 0;
    reg signed [11:0] wx = 0;
    reg [3:0] tile = 0, px = 0, py = 0;
    reg [4:0] sprite_x = 0, power_x = 0;
    reg [5:0] sprite_y = 0, stage2_x = 0;
    reg [575:0] stage2_row = 0;
    reg [575:0] ending_row = 0;
    reg [5:0] ending_x = 0;
    reg ending_here = 0;
    reg [3:0] item_px = 0, item_py = 0, enemy_px = 0, enemy_py = 0;
    reg player_here = 0, coin_here = 0, item_here = 0, fire_here = 0, enemy_here = 0;
    reg turtle_here = 0, shell_here = 0;
    reg defeat_here = 0, defeat_worker = 0;
    reg [6:0] defeat_data = 0;
    reg [4:0] defeat_x = 0, defeat_y = 0;
    reg pixel_odd_x = 0, pixel_odd_y = 0;
    reg visible = 0, h_delay = 1, v_delay = 1;
    always @(posedge clk) begin
        if (h == 799) begin
            h <= 0;
            v <= v == 524 ? 0 : v+1'b1;
        end else h <= h+1'b1;
        visible <= h < 640 && v < 480;
        h_delay <= !(h >= 656 && h < 752);
        v_delay <= !(v >= 490 && v < 492);
        sx <= x; sy <= y; wx <= world_x;
        pixel_odd_x <= h[0]; pixel_odd_y <= v[0];
        px <= tx; py <= tile_y_next; tile <= tile_next;
        sprite_x <= facing_left ? ~{dx[3:0],h[0]} : {dx[3:0],h[0]};
        sprite_y <= sprite_y_next;
        power_x <= facing_left ? 5'd23-power_dx[4:0] : power_dx[4:0];
        stage2_x <= facing_left ? 6'd47-{power_dx[4:0],h[0]} : {power_dx[4:0],h[0]};
        // Read the block ROM alongside the raster coordinates to keep the VGA latency.
        stage2_row <= stage2_rows[{stage2_pose,stage2_y}];
        ending_here <= ending_laugh && ending_y < 32 && (ending_on_dounai || power_dx < 24);
        if (ending_laugh) begin
            ending_x <= ending_on_dounai ? {ending_dounai_dx[4:0],h[0]} : {power_dx[4:0],h[0]};
            ending_row <= ending_rows[{ending_actor,laugh_pose,ending_y[4:0],v[0]}];
        end
        player_here <= status != 1 && (form != 0 ? power_dx < 24 : dx < 16) && dy < height && (invincible == 0 || !invincible[2]);
        coin_here <= coin_next;
        item_here <= !intro && !cellar && item != 0 && ix < 14 && iy < 14;
        item_px <= ix[3:0]; item_py <= iy[3:0];
        enemy_here <= enemy_next; enemy_px <= enemy_local_x; enemy_py <= enemy_local_y[3:0];
        turtle_here <= turtle_next; shell_here <= shell_next; fire_here <= fire_next;
        defeat_here <= defeat_next; defeat_worker <= defeat_worker_next;
        defeat_x <= defeat_x_next; defeat_y <= defeat_y_next; defeat_data <= defeat_data_next;
    end

    wire [5:0] hud_col = sx[8:3];
    reg [7:0] letter;
    reg [11:0] ink, color, player_rgb, opening_sign;
    wire [9:0] stage2_offset = 4'd12*stage2_x;
    wire [11:0] stage2_rgb = stage2_row[stage2_offset+:12];
    wire [9:0] ending_offset = 4'd12*ending_x;
    wire [11:0] ending_rgb = ending_row[ending_offset+:12];
    wire [4:0] egg_bob = landing ? 5'd3 : !grounded && rising ? 5'd0 :
                        stride == 1 || stride == 3 ? 5'd2 : 5'd1;
    wire [2:0] egg = sprite_y >= egg_bob ?
        egg_pixel(sprite_x,sprite_y[4:0]-egg_bob) : 3'd0;
    wire [4:0] power_y = height == 32 ? sprite_y[5:1] : sprite_y[4:0];
    wire [2:0] power_pose = bubble_blowing ? 3'd5 :
                            status == 0 && grounded && !landing ? stride : 3'd0;
    wire [4:0] power_bob = landing && !bubble_blowing ? 5'd1 : 5'd0;
    wire [11:0] power_rgb = power_y >= power_bob ?
        power_dragon_pixel(power_x,power_y-power_bob,power_pose) : 12'd0;
    wire hud_bean = sx >= 106 && sx < 120 && sy >= 8 && sy < 22;
    wire [11:0] bean = rescue_pixel(5,hud_bean ? sx-9'd105 : {1'b0,px},
                                     hud_bean ? sy-9'd7 : {1'b0,sy[3:0]});
    wire [11:0] pickup = rescue_pixel(item == 2 ? 6 : item == 3 ? 7 : 5,
                                       {1'b0,item_px},{1'b0,item_py});
    wire [11:0] enemy_rgb = rescue_pixel(shell_here ? 2 : turtle_here ? 1 : 0,
                                         {1'b0,enemy_px},{1'b0,enemy_py});
    wire [11:0] defeat_rgb = defeat_pixel(defeat_x,defeat_y,defeat_data[4:0],
                                          defeat_data[6],defeat_worker,defeat_data[5]);
    wire [10:0] station_x = wx-RESCUE_STATION_X;
    wire at_station = wx >= 0 && !cellar;
    wire signed [11:0] intro_x = wx-INTRO_CAMERA;
    wire [4:0] walk_from_gate = rescue_frame <= 32 ? 0 :
        rescue_frame >= 84 ? 5'd13 : rescue_frame[6:2]-5'd8;
    wire [10:0] dounai_x = station_x-(11'd54-{6'b0,walk_from_gate});
    wire [8:0] dounai_y = sy-(rescue_frame < 84 && rescue_frame[2] ? 9'd182 : 9'd183);
    wire dounai_here = !ending_laugh && at_station && rescue_frame > 32 && dounai_x < 24 && dounai_y < 25;
    wire [5:0] dounai_px = {dounai_x[4:0],pixel_odd_x};
    wire [5:0] dounai_py = {dounai_y[4:0],pixel_odd_y};
    wire [11:0] dounai = dounai_pixel(dounai_px,dounai_py);
    wire [8:0] gate_bottom = 9'd205-(rescue_frame > 32 ? 9'd40 : {2'b0,rescue_frame});
    wire [7:0] cloud_x = sx[7:0]+{1'b0,camera[8:2]};
    wire cloud = (sy >= 61 && sy < 68 && cloud_x >= 24 && cloud_x < 64) ||
                 (sy >= 56 && sy < 68 && cloud_x >= 31 && cloud_x < 55) ||
                 (sy >= 52 && sy < 63 && cloud_x >= 38 && cloud_x < 48) ||
                 (sy >= 94 && sy < 100 && cloud_x >= 135 && cloud_x < 160) ||
                 (sy >= 90 && sy < 100 && cloud_x >= 144 && cloud_x < 154);
    wire [7:0] hill_x = cloud_x;
    wire [7:0] hill_edge = hill_x[6] ? {2'b0,~hill_x[5:0]} : {2'b0,hill_x[5:0]};
    wire [8:0] hill_top = 207-{2'b0,hill_edge[5:1],2'b0};
    wire [2:0] letter_y = sy[2:0];

    always @* begin
        letter = 0;
        ink = 12'hffc;
        if (sy[4:3] == 0) begin
            case (hud_col)
                2: letter="R"; 3: letter="E"; 4: letter="S";
                5: letter="C"; 6: letter="U"; 7: letter="E";
                14: letter="B"; 15: letter="E"; 16: letter="A"; 17: letter="N"; 18: letter="S";
                23: letter="W"; 24: letter="O"; 25: letter="R"; 26: letter="L"; 27: letter="D";
                33: letter="T"; 34: letter="I"; 35: letter="M"; 36: letter="E";
                default: letter=0;
            endcase
        end else if (sy[4:3] == 1) begin
            ink=12'hfff;
            case (hud_col)
                2: letter={4'h3,score[23:20]}; 3: letter={4'h3,score[19:16]};
                4: letter={4'h3,score[15:12]}; 5: letter={4'h3,score[11:8]};
                6: letter={4'h3,score[7:4]}; 7: letter={4'h3,score[3:0]};
                15: letter="X"; 16: letter={4'h3,coins[7:4]}; 17: letter={4'h3,coins[3:0]};
                24: letter="1"; 25: letter="-"; 26: letter="1";
                33: letter={4'h3,time_left[11:8]}; 34: letter={4'h3,time_left[7:4]};
                35: letter={4'h3,time_left[3:0]};
                default: letter=0;
            endcase
        end else if (sy[4:3] == 2) begin
            ink=12'hacf;
            case (hud_col)
                2: letter="L"; 3: letter="I"; 4: letter="V";
                5: letter="E"; 6: letter="S"; 8: letter={4'h3,lives};
                14: letter=status == 1 ? "T" : status == 2 ? "C" : status == 3 ? "S" : status == 4 ? "R" : cellar ? "C" : 0;
                15: letter=status == 1 ? "R" : status == 2 ? "L" : status == 3 ? "A" : status == 4 ? "E" : cellar ? "E" : 0;
                16: letter=status == 1 ? "Y" : status == 2 ? "E" : status == 3 ? "V" : status == 4 ? "S" : cellar ? "L" : 0;
                17: letter=status == 2 ? "A" : status == 3 ? "E" : status == 4 ? "C" : cellar ? "L" : 0;
                18: letter=status == 2 ? "R" : status == 3 ? "D" : status == 4 ? "U" : cellar ? "A" : 0;
                19: letter=status == 4 ? "E" : cellar ? "R" : 0;
                24: letter=status == 1 || status == 3 ? "P" : 0; 25: letter=status == 1 || status == 3 ? "R" : 0;
                26: letter=status == 1 || status == 3 ? "E" : 0; 27: letter=status == 1 || status == 3 ? "S" : 0;
                28: letter=status == 1 || status == 3 ? "S" : 0;
                30: letter=status == 1 || status == 3 ? "E" : 0; 31: letter=status == 1 || status == 3 ? "N" : 0;
                32: letter=status == 1 || status == 3 ? "T" : 0; 33: letter=status == 1 || status == 3 ? "E" : 0;
                34: letter=status == 1 || status == 3 ? "R" : 0;
                default: letter=0;
            endcase
        end

        color = cellar ? 12'h224 : 12'h5be;
        if (cellar) begin
            if ((sy[3:0] == 0 && wx[4:0] > 2) || wx[4:0] == {sy[4],4'b0}) color = 12'h335;
        end else begin
            if (cloud) color = 12'hdef;
            if (sy >= hill_top) color = sy < hill_top+9'd16 ? 12'h9dc : 12'h8c9;
            if (sy >= 195-(hill_edge>>2)) color = 12'hacd;
            if (wx[7:0] >= 184 && wx[7:0] < 222 && sy >= 202 && sy < 208) color=12'h497;
            if (wx[7:0] >= 191 && wx[7:0] < 216 && sy >= 198 && sy < 208) color=12'h497;
            if (at_station && station_x >= 6 && station_x < 82 && sy >= 151 && sy < 208) begin
                color = sy[2:0] == 0 || station_x[2:0] == 0 ? 12'hba7 : 12'hfd9;
                if (station_x >= 23 && station_x < 67 && sy >= 159) begin
                    color = sy >= 204 ? 12'h642 : 12'h335;
                    if (sy < gate_bottom) color = sy[2:0] == 0 ? 12'h257 :
                        station_x[2:0] == 1 ? 12'hadc : 12'h489;
                end
            end
            if (at_station && sy >= 133 && sy < 153 &&
                station_x+(sy-9'd133) >= 19 && station_x < 88 &&
                station_x < 70+(sy-9'd133))
                color = sy >= 150 ? 12'ha53 : station_x[3:0] == -sy[3:0] ? 12'hc64 : 12'hf86;
            if (at_station && sy >= 120 && sy < 134 && station_x >= 48 && station_x < 62)
                color = sy >= 131 ? 12'h753 : station_x < 51 ? 12'h267 :
                    rescue_frame[3] ? 12'heff : 12'h6de;
        end

        // The opening occupies the screen before the level's x=0 boundary.
        opening_sign = 0;
        if (!cellar && wx < 0 && intro_x >= 0 && intro_x < 295 && sy >= 36 && sy < 208)
            opening_sign = title_pixel(intro_x[8:0],sy);
        if (opening_sign != 0) color = opening_sign;

        case (tile)
            SOIL: begin
                color = 12'hc75;
                if (py == 0 || px == 0) color=12'h965;
                if (px[2:0] == 3 && py[2:0] == 5) color=12'hb64;
                if (sy[7:4] == 13 && py < 4) color=py == 0 ? 12'h584 :
                    ((py == 3 && px[1:0] < 2) ? 12'h795 : 12'hbd5);
            end
            BRICK: begin
                color=12'hc65;
                if (py == 0 || py == 8 || (py < 8 ? px==0 : px==8)) color=12'h833;
                if (py == 1 || py == 9) color=12'he96;
            end
            RED_BOX, BLUE_BOX, BEAN_BOX, USED: begin
                color = tile == RED_BOX ? 12'he65 : tile == BLUE_BOX ? 12'h59d :
                        tile == BEAN_BOX ? 12'hda4 : 12'h976;
                if (px == 0 || px == 15 || py == 0 || py == 15) color=12'h644;
                else if (px == 1 || py == 1) color=12'hfda;
                else if (tile != USED && py >= 4 && py <= 11 &&
                    ((px >= 6 && px <= 9 && py >= 7) || (px >= 7 && px <= 8)))
                    color=12'hffe;
            end
            PIPE: begin
                color=wx[4:0] < 3 || wx[4:0] > 27 ? 12'h257 :
                      wx[4:0] < 10 ? 12'h9ed : wx[4:0] < 21 ? 12'h5bb : 12'h387;
                if (py == 0 || py == 5) color=12'h255;
                if (py == 1) color=12'hbff;
            end
            STONE: begin
                color=cellar ? 12'h557 : 12'hb74;
                if (py < 2 || px == 1) color=cellar ? 12'h88a : 12'hae5;
                if (py > 13 || px > 13) color=cellar ? 12'h335 : 12'h643;
            end
            default: begin end
        endcase

        if (coin_here && bean != 0) color=bean;
        if (item_here && pickup != 0) color=pickup;
        if (defeat_here && defeat_rgb != 0) color=defeat_rgb;
        if (enemy_here && enemy_rgb != 0) color=enemy_rgb;
        if (fire_here) color=(wx[1:0] == 1 && sy[1:0] == 1) ? 12'hdff : 12'h6de;
        if (dounai_here && dounai != 0) color=dounai;
        player_rgb = 0;
        case (form)
            0: player_rgb = egg_color(egg);
            1: player_rgb = stage2_rgb;
            2: player_rgb = power_rgb;
            default: player_rgb = 0;
        endcase
        if (ending_here && ending_rgb != 0) color = ending_rgb;
        if (!ending_laugh && player_here && player_rgb != 0)
            color = status == 5 && death_frame < 8 && death_frame[1] ? 12'hfff : player_rgb;
        if (sy < 32) begin
            color=sy == 30 ? 12'h7ac : sy == 31 ? 12'hdef : 12'h126;
            if (hud_bean && bean != 0) color=bean;
            if (glyph(letter,sx[2:0],letter_y)) color=ink;
        end
    end

    always @(posedge clk) begin
        rgb <= visible ? color : 0;
        hs <= h_delay;
        vs <= v_delay;
    end
endmodule
