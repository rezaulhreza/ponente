class_name Hud extends Control
# Minimal instruments: rev arc, gear and speed bottom right, lap times top left. Everything else appears only when needed.
var game: Node; var f: Font; var fm: Font; var msg := ""; var msg_t := 0.0; var ban := []; var ban_t := 0.0; var shown_rpm := 0.0; var shade: GradientTexture2D; var dial: ShaderMaterial; var time: Label; var key := []
const INK := Color(0.96, 0.96, 0.94); const DIM := Color(0.96, 0.96, 0.94, 0.72); const HOT := Color(0.98, 0.30, 0.10); const GOOD := Color(0.45, 0.86, 0.50); const SH := Color(0, 0, 0, 0.42)
static func clock(t: float) -> String: return "%d:%06.3f" % [int(t / 60.0), fmod(t, 60.0)] if t > 0.0 else "-:--.---"
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); mouse_filter = MOUSE_FILTER_IGNORE; f = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"); fm = load("res://assets/fonts/BarlowCondensed-Medium.ttf")
	var g := Gradient.new(); g.colors = [Color(0.02, 0.025, 0.03, 0.62), Color(0.02, 0.025, 0.03, 0.0)]; shade = GradientTexture2D.new(); shade.gradient = g; shade.fill = GradientTexture2D.FILL_RADIAL; shade.fill_from = Vector2(0.5, 0.5); shade.fill_to = Vector2(1.0, 0.5)
	dial = ShaderMaterial.new(); dial.shader = load("res://shaders/dial.gdshader"); dial.set_shader_parameter("red", Car.REDLINE / 10000.0); var r := ColorRect.new(); r.material = dial; r.mouse_filter = MOUSE_FILTER_IGNORE; r.set_anchors_preset(PRESET_BOTTOM_RIGHT); r.offset_left = -302; r.offset_top = -280; r.offset_right = -2; r.offset_bottom = -20; add_child(r)
	time = Label.new(); time.position = Vector2(44, 12); time.add_theme_font_override("font", f); time.add_theme_font_size_override("font_size", 50); time.add_theme_color_override("font_color", INK); time.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.45)); time.add_theme_constant_override("shadow_offset_x", 0); time.add_theme_constant_override("shadow_offset_y", 2); add_child(time)
func toast(s: String, t := 2.0) -> void: msg = s; msg_t = t
func banner(a: String, b: String, c: String) -> void: ban = [a, b, c]; ban_t = 5.0
func _process(dt: float) -> void:
	msg_t -= dt; ban_t -= dt
	if not visible: return
	var car: Car = game.car; shown_rpm = lerpf(shown_rpm, car.rpm, 1.0 - exp(-dt * 30.0)); dial.set_shader_parameter("rev", clampf(shown_rpm / 10000.0, 0.001, 1.0)); dial.set_shader_parameter("hot", 1.0 if shown_rpm > Car.REDLINE * 0.945 else 0.0); dial.set_shader_parameter("throttle", car.throttle); dial.set_shader_parameter("brake", car.brake)
	var v := int(absf(car.fwd_speed) * (2.23694 if game.opt.mph else 3.6) + 0.5); var fades := msg_t > -0.1 or ban_t > -0.1; var k := [v, car.gear, shown_rpm > Car.REDLINE * 0.945, car.tc_cut > 0.05, car.abs_active, car.automatic, car.stalled, game.wrong > 1.2, game.off_t > 2.0, game.best, game.last_lap, 0.0 if is_nan(game.delta) else snappedf(game.delta, 0.01), size, game.opt.show_fps and Engine.get_frames_drawn() % 20 == 0]
	if fades or k != key: key = k; queue_redraw()
	if game.timed: time.text = clock(game.lap_t) if game.running else "0:00.000"
	time.visible = game.timed
func _t(p: Vector2, s: String, sz: int, c: Color, al := 0, fo: Font = null) -> void:
	var o := fo if fo else f; var w := o.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x; var q := p - Vector2(w * [0.0, 0.5, 1.0][al], 0); draw_string(o, q + Vector2(0, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, Color(0, 0, 0, 0.45 * c.a)); draw_string(o, q, s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
func _draw() -> void:
	var car: Car = game.car; var c := Vector2(size.x - 172, size.y - 150); var hot := shown_rpm > Car.REDLINE * 0.945
	var g := "R" if car.gear < 0 else "N" if car.gear == 0 else str(car.gear); _t(c + Vector2(0, -26), g, 46, HOT if hot else DIM, 1); var v := absf(car.fwd_speed) * (2.23694 if game.opt.mph else 3.6); _t(c + Vector2(0, 40), str(int(v + 0.5)), 78, INK, 1); _t(c + Vector2(0, 66), "mph" if game.opt.mph else "km/h", 20, DIM, 1, fm)
	if car.tc_cut > 0.05: _t(Vector2(c.x - 132, c.y + 62), "TC", 20, HOT, 1)
	if car.abs_active: _t(Vector2(c.x - 132, c.y + 38), "ABS", 20, HOT, 1)
	if not car.automatic: _t(c + Vector2(36, -30), "M", 18, DIM, 0, fm)
	var y := 62.0
	if game.timed:
		draw_texture_rect(shade, Rect2(-260, -170, 760, 480), false)
		_t(Vector2(44, y + 30), "Best  " + clock(game.best), 22, DIM, 0, fm)
		if game.last_lap > 0.0: _t(Vector2(44, y + 56), "Last  " + clock(game.last_lap), 22, DIM, 0, fm)
		if game.running and not is_nan(game.delta): _t(Vector2(232, y - 4), "%+.2f" % game.delta, 30, GOOD if game.delta < 0.0 else HOT)
	if game.opt.show_fps: _t(Vector2(size.x - 40, 48), "%d fps" % Engine.get_frames_per_second(), 20, DIM, 2, fm)
	if game.wrong > 1.2: _t(Vector2(size.x * 0.5, size.y * 0.30), "Wrong way", 44, HOT, 1)
	elif game.off_t > 2.0: _t(Vector2(size.x * 0.5, size.y * 0.30), "%s  returns you to the road" % Controls.hint("reset"), 28, INK, 1, fm)
	elif car.stalled: _t(Vector2(size.x * 0.5, size.y * 0.30), "Stalled. Press the clutch to restart", 28, INK, 1, fm)
	if msg_t > 0.0: _t(Vector2(size.x * 0.5, size.y - 74), msg, 26, Color(INK, clampf(msg_t * 2.0, 0.0, 1.0)), 1, fm)
	if ban_t > 0.0: var al := clampf(ban_t * 1.5, 0.0, 1.0); draw_texture_rect(shade, Rect2(size.x * 0.5 - 330, -50, 660, 380), false, Color(1, 1, 1, al)); _t(Vector2(size.x * 0.5, 104), ban[0], 26, Color(INK, al * 0.8), 1, fm); _t(Vector2(size.x * 0.5, 164), ban[1], 66, Color(INK, al), 1); _t(Vector2(size.x * 0.5, 196), ban[2], 24, Color(GOOD if ban[2].contains("faster") else INK, al), 1, fm)
