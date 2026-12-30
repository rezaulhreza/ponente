class_name Menu extends Control
# Main menu, pause, settings, controls and wheel calibration. Works with controller, keyboard, mouse and wheel pedals.
var game: Node; var f: Font; var fm: Font; var page := ""; var stack := []; var box: VBoxContainer; var title: Label; var sub: Label; var hint: Label; var scrim: TextureRect; var scroll: ScrollContainer; var rows := []; var cal := {}; var dev := -1; var pedal := [false, false]; var waiting: Button
const INK := Color(0.96, 0.96, 0.94); const HOT := Color(0.98, 0.30, 0.10)
func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT); process_mode = PROCESS_MODE_ALWAYS; f = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"); fm = load("res://assets/fonts/BarlowCondensed-Medium.ttf"); var g := Gradient.new(); g.colors = [Color(0.02, 0.025, 0.03, 0.88), Color(0.02, 0.025, 0.03, 0.62), Color(0.02, 0.025, 0.03, 0.0)]; g.offsets = [0.0, 0.32, 0.62]; var gt := GradientTexture2D.new(); gt.gradient = g; scrim = TextureRect.new(); scrim.texture = gt; scrim.set_anchors_and_offsets_preset(PRESET_FULL_RECT); scrim.mouse_filter = MOUSE_FILTER_IGNORE; add_child(scrim)
	title = _label("", 76, f, Vector2(84, 74)); sub = _label("", 22, fm, Vector2(88, 162)); sub.modulate.a = 0.7; hint = _label("", 19, fm, Vector2.ZERO); hint.set_anchors_preset(PRESET_BOTTOM_LEFT); hint.position = Vector2(88, -58); hint.modulate.a = 0.6
	scroll = ScrollContainer.new(); scroll.set_anchors_preset(PRESET_LEFT_WIDE); scroll.offset_left = 80; scroll.offset_top = 218; scroll.offset_right = 700; scroll.offset_bottom = -84; scroll.follow_focus = true; scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED; add_child(scroll); box = VBoxContainer.new(); box.size_flags_horizontal = SIZE_EXPAND_FILL; box.add_theme_constant_override("separation", 2); scroll.add_child(box); Controls.captured.connect(func(_a): waiting = null; _build(page))
func _label(s: String, sz: int, fo: Font, p: Vector2) -> Label: var l := Label.new(); l.text = s; l.position = p; l.add_theme_font_override("font", fo); l.add_theme_font_size_override("font_size", sz); l.add_theme_color_override("font_color", INK); add_child(l); return l
func open(p: String) -> void: visible = true; stack.clear(); _build(p)
func close() -> void: visible = false; release_focus(); for c in box.get_children(): c.queue_free()
func go(p: String) -> void: stack.append(page); _build(p)
func back() -> void:
	if stack.size(): game.apply(); game.save(); Controls.save_cfg(); _build(stack.pop_back())
	elif page == "pause": game.resume()
func refresh_hint() -> void: hint.text = "%s   %s select   %s back" % [["Arrow keys move", "D-pad or left stick moves", "Paddles move"][Controls.kind], ["Enter", "Cross" if Controls.active in Controls.devices and Controls.devices[Controls.active].vid == 0x054c else "A", "Accelerator"][Controls.kind], ["Esc", "Circle" if Controls.active in Controls.devices and Controls.devices[Controls.active].vid == 0x054c else "B", "Brake"][Controls.kind]]
func item(s: String, fn: Callable, val := Callable(), step := Callable()) -> Button:
	var b := Button.new(); b.flat = true; b.alignment = HORIZONTAL_ALIGNMENT_LEFT; b.text = s; b.custom_minimum_size = Vector2(0, 46 if val.is_valid() or step.is_valid() else 54); b.add_theme_font_override("font", f); b.add_theme_font_size_override("font_size", 25 if val.is_valid() else 34); b.add_theme_color_override("font_color", Color(INK, 0.72)); b.add_theme_color_override("font_focus_color", INK); b.add_theme_color_override("font_hover_color", INK); b.add_theme_color_override("font_pressed_color", HOT)
	for st in ["normal", "hover", "pressed", "focus"]: var sb := StyleBoxFlat.new(); sb.bg_color = Color(1, 1, 1, 0.0 if st == "normal" else 0.07 if st != "focus" else 0.10); sb.content_margin_left = 14; sb.border_width_left = 4 if st == "focus" else 0; sb.border_color = HOT; b.add_theme_stylebox_override(st, sb)
	if val.is_valid(): var l := Label.new(); l.text = str(val.call()); l.add_theme_font_override("font", fm); l.add_theme_font_size_override("font_size", 25); l.add_theme_color_override("font_color", INK); l.set_anchors_and_offsets_preset(PRESET_FULL_RECT); l.offset_right = -18; l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT; l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER; l.mouse_filter = MOUSE_FILTER_IGNORE; b.add_child(l); b.set_meta("val", val); b.set_meta("lab", l)
	if step.is_valid(): b.set_meta("step", step)
	b.pressed.connect(_press.bind(fn, step))
	b.mouse_entered.connect(b.grab_focus); b.focus_entered.connect(_snd.bind("ui_move")); box.add_child(b); rows.append(b); return b
func _press(fn: Callable, step: Callable) -> void:
	_snd("ui_ok")
	if fn.is_valid(): fn.call()
	elif step.is_valid():
		step.call(1); _vals()
func _slide(n: int, d: Dictionary, k: String, lo: float, hi: float, st: float) -> void:
	d[k] = clampf(snappedf(float(d[k]) + n * st, st), lo, hi)
	if Controls.force: Controls.force.call("set_range", int(Controls.cfg.wheel_range))
	game.apply()
func _snd(n: String) -> void:
	if game.snd and visible: game.snd.play(load("res://assets/audio/%s.wav" % n), 0.35)
func _vals() -> void:
	for b in rows:
		if is_instance_valid(b) and b.has_meta("val"): b.get_meta("lab").text = str(b.get_meta("val").call())
func pick(s: String, d: Dictionary, k: String, names: Array) -> void: item(s, Callable(), func(): return names[clampi(int(d[k]), 0, names.size() - 1)], func(n): d[k] = (posmod(int(d[k]) + n, names.size()) if typeof(d[k]) != TYPE_BOOL else not d[k]); game.apply())
func slide(s: String, d: Dictionary, k: String, lo: float, hi: float, st: float, fmt := "%d%%", mul := 100.0) -> void: item(s, Callable(), func(): return fmt % roundi(float(d[k]) * mul), _slide.bind(d, k, lo, hi, st))
func note(s: String) -> void: var l := Label.new(); l.text = s; l.add_theme_font_override("font", fm); l.add_theme_font_size_override("font_size", 20); l.add_theme_color_override("font_color", Color(INK, 0.62)); l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART; l.custom_minimum_size = Vector2(560, 0); box.add_child(l)
func _build(p: String) -> void:
	var keep := -1
	if p == page:
		for i in rows.size():
			if is_instance_valid(rows[i]) and rows[i].has_focus(): keep = i
	page = p; rows.clear(); cal = {}
	for ch in box.get_children():
		box.remove_child(ch); ch.queue_free()
	var o: Dictionary = game.opt; var c: Dictionary = Controls.cfg; sub.text = ""
	match p:
		"main":
			title.text = "PONENTE"; sub.text = "%s     Best lap %s" % [Car.spec.name, Hud.clock(game.best)] if game.best > 0.0 else Car.spec.name
			item("Timed laps", func(): game.start(true)); item("Free drive", func(): game.start(false)); item("Paint", Callable(), func(): return CarVisual.PAINTS[o.paint][0], func(n): o.paint = posmod(o.paint + n, CarVisual.PAINTS.size()); game.apply()); item("Settings", go.bind("settings")); item("Controls", go.bind("controls")); item("Quit", func(): game.save(); get_tree().quit())
		"pause": title.text = "Paused"; item("Continue", game.resume); item("Restart lap", func(): game.resume(); game.restart()); item("Return to road", func(): game.resume(); game.recover()); item("Settings", go.bind("settings")); item("Controls", go.bind("controls")); item("Main menu", game.to_menu)
		"settings":
			title.text = "Settings"; pick("Gearbox", o, "automatic", ["Manual", "Automatic"]); pick("Anti-lock brakes", o, "abs", ["Off", "On"]); pick("Traction control", o, "tc", ["Off", "Sport", "Safe"]); pick("Stability control", o, "stability", ["Off", "On"]); slide("Drift correction (controller)", o, "steer_help", 0.0, 1.0, 0.05)
			pick("Picture quality", o, "quality", Quality.NAMES); slide("Field of view", o, "fov", 0.8, 1.3, 0.05); pick("Full screen", o, "fullscreen", ["Off", "On"]); pick("Steady camera", o, "reduce_motion", ["Off", "On"]); pick("Instruments", o, "hud", ["Hidden", "Shown"]); pick("Speed", o, "mph", ["km/h", "mph"]); pick("Frame rate counter", o, "show_fps", ["Off", "On"])
			slide("Volume", o, "vol_master", 0, 1, 0.05); slide("Engine", o, "vol_car", 0, 1, 0.05); slide("Tyres", o, "vol_tyres", 0, 1, 0.05); slide("Surroundings", o, "vol_world", 0, 1, 0.05); item("Back", back)
		"controls":
			title.text = "Controls"; item("Keyboard", func(): dev = -1; go("bind"))
			for d in Controls.devices: var n: String = Controls.devices[d].name; item(n, func(): dev = d; go("bind"))
			item("Controller feel", go.bind("pad")); item("Wheel and force feedback", go.bind("wheel")); item("Back", back)
			if Controls.devices.is_empty(): note("Connect a controller or wheel at any time. It is detected automatically.")
		"pad": title.text = "Controller"; slide("Stick dead zone", c, "pad_dead", 0.0, 0.3, 0.01); slide("Steering curve", c, "pad_curve", 1.0, 3.0, 0.1, "%d%%"); slide("Trigger dead zone", c, "trigger_dead", 0.0, 0.3, 0.01); slide("Look speed", c, "look_sens", 0.3, 1.0, 0.05); slide("Vibration", c, "rumble", 0.0, 1.0, 0.1); slide("Trigger resistance", c, "triggers", 0.0, 1.0, 0.1); slide("Keyboard steering speed", c, "key_rate", 0.4, 2.0, 0.1); item("Back", back)
		"wheel":
			title.text = "Wheel"; slide("Rotation of the wheel", c, "wheel_range", 180, 1080, 30, "%d°", 1.0); slide("Rotation used in game", c, "wheel_lock", 180, 1080, 30, "%d°", 1.0); slide("Steering linearity", c, "wheel_linear", 0.6, 2.0, 0.05); slide("Wheel dead zone", c, "wheel_dead", 0.0, 0.1, 0.005, "%d‰", 1000.0); slide("Pedal dead zone", c, "pedal_dead", 0.0, 0.2, 0.01); slide("Brake curve", c, "brake_curve", 1.0, 3.0, 0.1)
			slide("Force strength", c, "ffb", 0.0, 1.0, 0.05); slide("Road feel", c, "ffb_road", 0.0, 1.0, 0.05); slide("Damping", c, "ffb_damper", 0.0, 1.0, 0.05); pick("Reverse force", c, "ffb_invert", ["Off", "On"]); item("Back", back); note(_ffb_status())
		"bind":
			title.text = "Keyboard" if dev < 0 else Controls.devices[dev].name if dev in Controls.devices else "Disconnected"
			if dev >= 0 and dev not in Controls.devices: item("Back", back); _focus(0); return
			if dev >= 0: item("Calibrate pedals and steering", go.bind("cal"))
			for a in Controls.ANALOG + Controls.BUTTONS:
				if a.begins_with("gear_") and (dev < 0 or not Controls.devices[dev].wheel): continue
				var b := item(Controls.LABEL[a], func(): pass, func(): return Controls.describe(dev, a)); b.pressed.connect(func(): waiting = b; b.get_meta("lab").text = "Press now, Esc to cancel"; Controls.capture.call_deferred(a))
			item("Restore defaults", func(): Controls.reset_binds(dev); _build("bind")); item("Back", back)
		"cal": title.text = "Calibrate"; cal = {step = 0, lo = {}, hi = {}, rest = {}, bars = [], text = null}; _cal_step()
	refresh_hint(); _focus(keep)
func _focus(i: int) -> void:
	await get_tree().process_frame
	if rows.is_empty() or not visible: return
	var b = rows[clampi(i, 0, rows.size() - 1)]
	if is_instance_valid(b) and b.is_inside_tree(): b.grab_focus()
func _ffb_status() -> String:
	var fo: Object = Controls.force
	if fo == null: return "Force feedback needs the native add-on, which did not load. Steering, pedals and shifter still work."
	return str(fo.call("status"))
# calibration: rest, then full travel of each control in turn
const CAL := [["Centre the wheel and release every pedal.", ""], ["Turn the wheel fully left.", "steer_left"], ["Turn the wheel fully right.", "steer_right"], ["Press the accelerator to the floor.", "throttle"], ["Press the brake firmly.", "brake"], ["Press the clutch to the floor. No clutch: choose Next.", "clutch"]]
func _cal_step() -> void:
	for ch in box.get_children():
		box.remove_child(ch); ch.queue_free()
	rows.clear(); var st: int = cal.step
	if st >= CAL.size(): note("Calibration saved."); item("Done", back); _focus(0); return
	note("Step %d of %d" % [st + 1, CAL.size()]); note(CAL[st][0]); cal.bars = []
	for a in 6: var pb := ProgressBar.new(); pb.min_value = -1.0; pb.max_value = 1.0; pb.show_percentage = false; pb.custom_minimum_size = Vector2(520, 10); box.add_child(pb); cal.bars.append(pb)
	cal.lo = {}; item("Next", _cal_next); item("Cancel", back); _focus(0)
func _cal_next() -> void:
	var a: String = CAL[cal.step][1]
	if a == "":
		for i in 10: cal.rest[i] = Input.get_joy_axis(dev, i)
	else:
		var bi := -1; var bt := 0.25
		for i in cal.lo:
			var tr := absf(float(cal.lo[i]) - float(cal.rest.get(i, 0.0)))
			if tr > bt: bt = tr; bi = i
		if bi >= 0: Controls.set_calibration(dev, a, bi, cal.rest.get(bi, 0.0), lerpf(cal.rest.get(bi, 0.0), cal.lo[bi], 0.98))
		elif a == "clutch": Controls.table(dev)["clutch"] = []; Controls.save_cfg()
	cal.step += 1; _cal_step()
func _process(_dt: float) -> void:
	if not visible: return
	if page == "cal" and cal.has("bars") and dev in Controls.devices:
		for i in cal.bars.size():
			if is_instance_valid(cal.bars[i]): cal.bars[i].value = Input.get_joy_axis(dev, i)
		for i in 10:
			var v := Input.get_joy_axis(dev, i)
			if not cal.lo.has(i) or absf(v - float(cal.rest.get(i, 0.0))) > absf(float(cal.lo[i]) - float(cal.rest.get(i, 0.0))): cal.lo[i] = v
	elif Controls.is_wheel() and Controls.cap == "":
		var t: bool = Controls.throttle > 0.6; var b: bool = Controls.brake > 0.6; var fo := get_viewport().gui_get_focus_owner()
		if t and not pedal[0] and fo is Button: fo.pressed.emit()
		if b and not pedal[1]: back()
		pedal = [t, b]
func _input(e: InputEvent) -> void:
	if not visible or Controls.cap != "" or waiting: return
	if e.is_action_pressed("ui_cancel"): get_viewport().set_input_as_handled(); _snd("ui_move"); back(); return
	var d := 1 if e.is_action_pressed("ui_right", true) else -1 if e.is_action_pressed("ui_left", true) else 0
	if d == 0: return
	var fo := get_viewport().gui_get_focus_owner(); get_viewport().set_input_as_handled()
	if fo and fo.has_meta("step"):
		_snd("ui_move"); fo.get_meta("step").call(d); _vals()
func paddle(d: int) -> void:
	var fo := get_viewport().gui_get_focus_owner()
	if visible and fo in rows: rows[posmod(rows.find(fo) - d, rows.size())].grab_focus()
