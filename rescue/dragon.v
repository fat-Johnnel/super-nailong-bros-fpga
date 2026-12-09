module dragon (
    input clk, btn_up, btn_down, btn_left, btn_right, btn_center, restart_switch, new_game_switch,
    input ps2_clk, ps2_data,
    input pc_uart_rx,
    output pc_uart_tx,
    output [3:0] vga_r, vga_g, vga_b,
    output vga_hs, vga_vs
);
    reg [1:0] divider = 0;
    always @(posedge clk) divider <= divider+1'b1;
    wire pixel_clk;
    BUFG pixel_buffer (.I(divider[1]), .O(pixel_clk));

    (* ASYNC_REG = "TRUE" *) reg [6:0] buttons_sync = 0, buttons_meta = 0;
    wire [6:0] button_pins = {new_game_switch,restart_switch,btn_center,btn_up,btn_down,btn_right,btn_left};
    reg [6:0] buttons = 0, observed = 0;
    reg [15:0] stable_count = 0;
    always @(posedge pixel_clk) begin
        buttons_meta <= button_pins;
        buttons_sync <= buttons_meta;
        if (buttons_sync != observed) begin
            stable_count <= 0;
            observed <= buttons_sync;
        end else if (!(&stable_count)) stable_count <= stable_count+1'b1;
        else buttons <= observed;
    end
    wire [6:0] keys;
    wire [6:0] controls = keys | buttons;
    dragon_controls keyboard (pixel_clk,ps2_clk,ps2_data,keys);

    wire frame_tick, facing_left, grounded, braking, rising, landing, cellar;
    wire bubble_blowing;
    wire [5:0] pc_keys;
    wire [1:0] audio_state;
    wire [3:0] enemy_audio_count;
    dragon_pc_input pc_input (
        .clk(pixel_clk), .frame_tick(frame_tick), .rx(pc_uart_rx), .audio_state(audio_state), .enemy_audio_count(enemy_audio_count),
        .tx(pc_uart_tx), .keys(pc_keys)
    );
    wire signed [11:0] player_x, camera;
    wire [10:0] item_x;
    wire [8:0] feet, item_y;
    wire [5:0] height;
    wire [1:0] form, fire_live;
    wire [2:0] status;
    wire [6:0] rescue_frame, death_frame;
    wire [2:0] stride;
    wire [6:0] invincible;
    wire [23:0] score;
    wire [7:0] coins;
    wire [11:0] time_left;
    wire [3:0] lives, bump_id, bump_age;
    wire [9:0] spent, enemy_states;
    wire [15:0] collected;
    wire [2:0] item;
    wire [54:0] enemy_positions;
    wire [29:0] enemy_drops;
    wire [34:0] enemy_defeats;
    wire [21:0] fire_positions;
    wire [17:0] fire_heights;

    dragon_game game (
        .clk(pixel_clk), .frame_tick(frame_tick), .left(controls[0] || pc_keys[0]), .right(controls[1] || pc_keys[1]),
        .down(controls[2] || pc_keys[2]), .jump(controls[3] || pc_keys[3]), .run(controls[4]), .attack(pc_keys[5]), .start(controls[5]),
        .new_game(controls[6] || pc_keys[4]), .audio_state(audio_state), .enemy_audio_count(enemy_audio_count),
        .player_x(player_x), .camera(camera), .item_x(item_x), .feet(feet), .item_y(item_y),
        .height(height), .facing_left(facing_left), .grounded(grounded), .braking(braking),
        .form(form), .stride(stride), .rising(rising), .landing(landing), .status(status), .rescue_frame(rescue_frame), .death_frame(death_frame), .invincible(invincible),
        .bubble_blowing(bubble_blowing),
        .cellar(cellar), .score(score), .coins(coins), .time_left(time_left), .lives(lives),
        .spent(spent), .collected(collected), .bump_id(bump_id), .bump_age(bump_age), .item(item),
        .enemy_positions(enemy_positions), .enemy_states(enemy_states), .enemy_drops(enemy_drops), .enemy_defeats(enemy_defeats),
        .fire_positions(fire_positions), .fire_heights(fire_heights), .fire_live(fire_live)
    );
    dragon_video video (
        .clk(pixel_clk), .frame_tick(frame_tick), .player_x(player_x), .camera(camera),
        .item_x(item_x), .feet(feet), .item_y(item_y), .height(height), .facing_left(facing_left),
        .grounded(grounded), .braking(braking), .form(form), .stride(stride), .rising(rising), .landing(landing), .status(status), .rescue_frame(rescue_frame), .death_frame(death_frame),
        .bubble_blowing(bubble_blowing),
        .invincible(invincible), .cellar(cellar), .score(score), .coins(coins),
        .time_left(time_left), .lives(lives), .spent(spent), .collected(collected),
        .bump_id(bump_id), .bump_age(bump_age), .item(item), .enemy_positions(enemy_positions),
        .enemy_states(enemy_states), .enemy_drops(enemy_drops), .enemy_defeats(enemy_defeats), .fire_positions(fire_positions), .fire_heights(fire_heights),
        .fire_live(fire_live), .rgb({vga_r,vga_g,vga_b}), .hs(vga_hs), .vs(vga_vs)
    );
endmodule
