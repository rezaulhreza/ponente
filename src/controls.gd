extends Node
# Autoload "Controls". Merges every connected device: gamepads, wheels, separate pedals and shifters, keyboard.
# Bindings are per device model, fully remappable, calibrated per axis, and saved in user://controls.cfg.
signal action(name: String)
signal device_changed(kind: String)
signal captured(act: String)
enum { KEY, PAD, WHEEL }
const ANALOG := ["steer_left", "steer_right", "throttle", "brake", "clutch", "handbrake"]
const BUTTONS := ["shift_up", "shift_down", "camera", "reset", "pause", "restart", "look_back", "gear_1", "gear_2", "gear_3", "gear_4", "gear_5", "gear_6", "gear_7", "gear_r"]
const LABEL := {steer_left = "Steer left", steer_right = "Steer right", throttle = "Accelerate", brake = "Brake", clutch = "Clutch", handbrake = "Handbrake", shift_up = "Gear up", shift_down = "Gear down", camera = "Change camera", reset = "Return to road", pause = "Pause", restart = "Restart lap", look_back = "Look behind", gear_1 = "Gear 1", gear_2 = "Gear 2", gear_3 = "Gear 3", gear_4 = "Gear 4", gear_5 = "Gear 5", gear_6 = "Gear 6", gear_7 = "Gear 7", gear_r = "Reverse"}
# binding: [type, index, from, to]   k = physical key, b = joystick button, a = joystick axis running from "from" (released) to "to" (full)
const KEYS := {steer_left = [["k", KEY_A], ["k", KEY_LEFT]], steer_right = [["k", KEY_D], ["k", KEY_RIGHT]], throttle = [["k", KEY_W], ["k", KEY_UP]], brake = [["k", KEY_S], ["k", KEY_DOWN]], clutch = [["k", KEY_SHIFT]], handbrake = [["k", KEY_SPACE]], shift_up = [["k", KEY_E]], shift_down = [["k", KEY_Q]], camera = [["k", KEY_C]], reset = [["k", KEY_R]], pause = [["k", KEY_ESCAPE]], restart = [["k", KEY_BACKSPACE]], look_back = [["k", KEY_B]]}
const PADS := {steer_left = [["a", 0, 0.0, -1.0]], steer_right = [["a", 0, 0.0, 1.0]], throttle = [["a", 5, 0.0, 1.0]], brake = [["a", 4, 0.0, 1.0]], clutch = [], handbrake = [["b", 0]], shift_up = [["b", 10]], shift_down = [["b", 9]], camera = [["b", 1]], reset = [["b", 3]], pause = [["b", 6]], restart = [["b", 4]], look_back = [["b", 8]]}
# pedals on wheels rest at +1 and reach -1. Axis order as reported by SDL on macOS; the calibration screen corrects any other layout.
const G29 := {steer_left = [["a", 0, 0.0, -1.0]], steer_right = [["a", 0, 0.0, 1.0]], throttle = [["a", 2, 1.0, -1.0]], brake = [["a", 3, 1.0, -1.0]], clutch = [["a", 1, 1.0, -1.0]], handbrake = [["b", 0]], shift_up = [["b", 4]], shift_down = [["b", 5]], camera = [["b", 2]], reset = [["b", 3]], pause = [["b", 9]], restart = [["b", 8]], look_back = [["b", 1]], gear_1 = [["b", 12]], gear_2 = [["b", 13]], gear_3 = [["b", 14]], gear_4 = [["b", 15]], gear_5 = [["b", 16]], gear_6 = [["b", 17]], gear_r = [["b", 18]]}
const GENERIC := {steer_left = [["a", 0, 0.0, -1.0]], steer_right = [["a", 0, 0.0, 1.0]], throttle = [["a", 2, 1.0, -1.0]], brake = [["a", 3, 1.0, -1.0]], clutch = [["a", 1, 1.0, -1.0]], handbrake = [["b", 0]], shift_up = [["b", 4]], shift_down = [["b", 5]], camera = [["b", 2]], reset = [["b", 3]], pause = [["b", 9]], restart = [["b", 8]], look_back = [["b", 1]]}
const WHEEL_VID := [0x046d, 0x044f, 0x0eb7, 0x346e, 0x3670, 0x11ff, 0x1fc9, 0x16d0, 0x0483, 0x3416, 0x2433]      # Logitech, Thrustmaster, Fanatec, Moza, Simagic and similar
const WHEEL_WORDS := ["wheel", "g25", "g27", "g29", "g920", "g923", "driving force", "momo", "t150", "t300", "t248", "t128", "tmx", "tx racing", "ts-pc", "t-gt", "fanatec", "clubsport", "csl", "podium", "moza", "simagic", "simucube", "vrs", "cammus", "racing", "pedal", "shifter", "handbrake"]
const PATH := "user://controls.cfg"

var steer := 0.0; var throttle := 0.0; var brake := 0.0; var clutch := 0.0; var handbrake := 0.0; var look := Vector2.ZERO
var kind := KEY; var active := -1; var has_clutch := false; var h_gear := -99; var h_used := false; var binds := {}; var devices := {}; var prev := {}; var cap := ""; var cap_base := {}; var cap_slot := "k"; var enabled := true
var cfg := {pad_dead = 0.08, pad_curve = 1.6, pad_smooth = 1.0, trigger_dead = 0.03, wheel_range = 900.0, wheel_lock = 900.0, wheel_linear = 1.0, wheel_dead = 0.0, pedal_dead = 0.03, brake_curve = 1.4, key_rate = 1.0, look_sens = 1.0, rumble = 1.0, triggers = 1.0, ffb = 0.8, ffb_road = 0.5, ffb_damper = 0.25, ffb_invert = false}
var key_steer := 0.0; var axis_seen := {}; var force: Object

func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; process_physics_priority = -50; load_cfg(); Input.joy_connection_changed.connect(_joy)
	for d in Input.get_connected_joypads(): _joy(d, true)
	if ClassDB.class_exists("WheelForce"): force = ClassDB.instantiate("WheelForce")
func _joy(d: int, on: bool) -> void:
	if not on:
		devices.erase(d); axis_seen.erase(d)
		if active == d: active = -1; _switch(KEY, -1)
		if force: force.call("rescan")
		return
	var inf := Input.get_joy_info(d); var nm := Input.get_joy_name(d); var vid := int(inf.get("vendor_id", 0)); var pid := int(inf.get("product_id", 0)); var low := (nm + " " + str(inf.get("raw_name", ""))).to_lower(); var wheel := WHEEL_WORDS.any(func(w): return low.contains(w)) or (WHEEL_VID.has(vid) and not Input.is_joy_known(d))
	if low.contains("controller") and Input.is_joy_known(d) and not low.contains("wheel"): wheel = false
	var id := "%04x:%04x" % [vid, pid] if vid else Input.get_joy_guid(d)
	devices[d] = {name = nm if nm != "" else "Controller", wheel = wheel, id = id, vid = vid, pid = pid, mapped = Input.is_joy_known(d)}
	if not binds.has(id): binds[id] = _defaults(d)
	if force: force.call("rescan"); force.call("set_range", int(cfg.wheel_range))
	if wheel or active < 0: _switch(WHEEL if wheel else PAD, d)
func _defaults(d: int) -> Dictionary:
	if not devices[d].wheel: return PADS.duplicate(true)
	return (G29 if devices[d].vid == 0x046d else GENERIC).duplicate(true)
func _switch(k: int, d: int) -> void:
	if k == kind and d == active: return
	kind = k; active = d; device_changed.emit(["Keyboard", "Controller", "Wheel"][k] if d < 0 else devices[d].name)
func table(d: int) -> Dictionary: return binds["kb"] if d < 0 else binds[devices[d].id]
func reset_binds(d: int) -> void: binds["kb" if d < 0 else devices[d].id] = KEYS.duplicate(true) if d < 0 else _defaults(d); save_cfg()
func load_cfg() -> void:
	binds = {kb = KEYS.duplicate(true)}; var c := ConfigFile.new()
	if c.load(PATH) != OK: return
	for k in c.get_section_keys("binds") if c.has_section("binds") else []: binds[k] = c.get_value("binds", k)
	for k in cfg: cfg[k] = c.get_value("cfg", k, cfg[k])
func save_cfg() -> void:
	var c := ConfigFile.new()
	for k in binds: c.set_value("binds", k, binds[k])
	for k in cfg: c.set_value("cfg", k, cfg[k])
	c.save(PATH)

func raw(d: int, b: Array) -> float:
	match b[0]:
		"k": return 1.0 if Input.is_physical_key_pressed(b[1]) else 0.0
		"b": return 1.0 if Input.is_joy_button_pressed(d, b[1]) else 0.0
		"a":
			var v := Input.get_joy_axis(d, b[1])
			if absf(float(b[2])) > 0.5 and not axis_seen.get(d, {}).has(b[1]): return 0.0      # a pedal reads 0 until it first moves
			return clampf((v - float(b[2])) / (float(b[3]) - float(b[2])), 0.0, 1.0)
	return 0.0
func value(d: int, act: String) -> float:
	var m := 0.0
	for b in table(d).get(act, []): m = maxf(m, raw(d, b))
	return m
static func dead(v: float, z: float) -> float: return clampf((v - z) / maxf(1.0 - z, 0.01), 0.0, 1.0)

func _physics_process(dt: float) -> void:
	if cap != "": return
	var kl := value(-1, "steer_left"); var kr := value(-1, "steer_right"); var ks := kr - kl; var rate := (3.4 if ks != 0.0 and signf(ks) == signf(key_steer) or key_steer == 0.0 else 7.0) * float(cfg.key_rate); key_steer = move_toward(key_steer, ks, dt * rate)
	var st := key_steer; var th := value(-1, "throttle"); var br := value(-1, "brake"); var cl := value(-1, "clutch"); var hb := value(-1, "handbrake"); var lk := Vector2.ZERO; var best := absf(ks) if kind == KEY else 0.0; has_clutch = false; h_gear = -99; var any_h := false; var hbound := false
	for d in devices:
		var w: bool = devices[d].wheel; var l := value(d, "steer_left"); var r := value(d, "steer_right"); var s := r - l; var pz: float = cfg.pedal_dead if w else cfg.trigger_dead; var t := dead(value(d, "throttle"), pz); var b := dead(value(d, "brake"), pz); var c := dead(value(d, "clutch"), pz)
		if w:
			s = signf(s) * dead(absf(s), cfg.wheel_dead); s = clampf(s * float(cfg.wheel_range) / float(cfg.wheel_lock), -1.0, 1.0); s = signf(s) * pow(absf(s), cfg.wheel_linear); b = pow(b, cfg.brake_curve)
			if not table(d).get("clutch", []).is_empty(): has_clutch = true
			for g in 8:
				var an := "gear_r" if g == 7 else "gear_%d" % (g + 1)
				if not table(d).get(an, []).is_empty(): hbound = true
				if value(d, an) > 0.5: h_gear = -1 if g == 7 else g + 1; any_h = true
		else:
			s = signf(s) * pow(dead(absf(s), cfg.pad_dead), cfg.pad_curve)
			var lx := Vector2(Input.get_joy_axis(d, JOY_AXIS_RIGHT_X), Input.get_joy_axis(d, JOY_AXIS_RIGHT_Y)); var m := dead(lx.length(), 0.14)
			if m > 0.0: lk = lx.normalized() * m * float(cfg.look_sens)
		if (kind == WHEEL and w) or (kind == PAD and d == active) or (kind != WHEEL and absf(s) > maxf(best, 0.12)): st = s; best = maxf(absf(s), 0.001)
		th = maxf(th, t); br = maxf(br, b); cl = maxf(cl, c); hb = maxf(hb, value(d, "handbrake"))
	if any_h: h_used = true
	elif h_used and hbound: h_gear = 0
	if value(-1, "look_back") > 0.5: lk = Vector2(1.36, 0.0)
	for d in devices:
		if value(d, "look_back") > 0.5: lk = Vector2(1.36, 0.0)
	steer = st; throttle = th; brake = br; clutch = cl; handbrake = hb; look = lk
	for d in [-1] + devices.keys():
		for a in BUTTONS:
			if a.begins_with("gear_") or a == "look_back": continue
			var k := "%d%s" % [d, a]; var on := value(d, a) > 0.5
			if on and not prev.get(k, false) and enabled: action.emit(a)
			prev[k] = on

func _input(e: InputEvent) -> void:
	if e is InputEventJoypadMotion:
		if not axis_seen.has(e.device): axis_seen[e.device] = {}
		axis_seen[e.device][e.axis] = true
	if cap != "": _capture(e); return
	if e is InputEventKey and e.pressed and not e.echo and kind != KEY and not (kind == WHEEL): _switch(KEY, active)
	elif e is InputEventJoypadButton and e.pressed or (e is InputEventJoypadMotion and absf(e.axis_value) > 0.45 and devices.has(e.device) and not devices[e.device].wheel): if devices.has(e.device): _switch(WHEEL if devices[e.device].wheel else PAD, e.device)
	elif e is InputEventJoypadMotion and devices.has(e.device) and devices[e.device].wheel and e.axis == 0 and absf(e.axis_value) > 0.08: _switch(WHEEL, e.device)
# remapping: press any key, button or axis. Axes are calibrated by where they rested and how far they travelled.
func capture(act: String) -> void:
	cap = act; cap_base.clear()
	for d in devices:
		for a in 10: cap_base["%d:%d" % [d, a]] = Input.get_joy_axis(d, a)
func _capture(e: InputEvent) -> void:
	var b := []; var d := -1
	if e is InputEventKey and e.pressed and not e.echo:
		if e.physical_keycode == KEY_ESCAPE and cap != "pause": cap = ""; captured.emit(""); get_viewport().set_input_as_handled(); return
		b = ["k", e.physical_keycode]
	elif e is InputEventJoypadButton and e.pressed: b = ["b", e.button_index]; d = e.device
	elif e is InputEventJoypadMotion:
		var base: float = cap_base.get("%d:%d" % [e.device, e.axis], 0.0); var trav: float = e.axis_value - base
		if absf(trav) > 0.6: var rest := signf(base) if absf(base) > 0.7 else 0.0; b = ["a", e.axis, rest, signf(trav) if rest == 0.0 else -rest]; d = e.device
	if b.is_empty(): return
	get_viewport().set_input_as_handled(); var t := table(d)
	for a in t: t[a] = t[a].filter(func(x): return x != b)
	t[cap] = [b]; var done := cap; cap = ""; save_cfg(); captured.emit(done)
func set_calibration(d: int, act: String, axis: int, from: float, to: float) -> void: table(d)[act] = [["a", axis, from, to]]; save_cfg()
func describe(d: int, act: String) -> String:
	var o := []
	for b in table(d).get(act, []):
		match b[0]:
			"k": o.append(OS.get_keycode_string(DisplayServer.keyboard_get_keycode_from_physical(b[1])) if DisplayServer.get_name() != "headless" else OS.get_keycode_string(b[1]))
			"b": o.append(_btn(d, b[1]))
			"a": o.append(_axis(d, b[1], b[3]))
	return " / ".join(o) if o.size() else "Not set"
func _btn(d: int, i: int) -> String:
	if devices[d].wheel or not devices[d].mapped: return "Button %d" % (i + 1)
	var ps: bool = devices[d].vid == 0x054c; return (["Cross", "Circle", "Square", "Triangle", "Create", "PS", "Options", "L3", "R3", "L1", "R1", "D-pad up", "D-pad down", "D-pad left", "D-pad right", "Mute", "", "", "", "", "Touchpad"] if ps else ["A", "B", "X", "Y", "View", "Guide", "Menu", "L3", "R3", "LB", "RB", "D-pad up", "D-pad down", "D-pad left", "D-pad right"])[i] if i < (21 if ps else 15) else "Button %d" % (i + 1)
func _axis(d: int, i: int, to: float) -> String:
	if devices[d].wheel or not devices[d].mapped: return "Axis %d%s" % [i + 1, "+" if to > 0 else "-"]
	return [["Left stick left", "Left stick right"], ["Left stick up", "Left stick down"], ["Right stick left", "Right stick right"], ["Right stick up", "Right stick down"], ["L2", "L2"], ["R2", "R2"]][i][1 if to > 0 else 0] if i < 6 else "Axis %d" % (i + 1)
func is_wheel() -> bool: return kind == WHEEL
func hint(act: String) -> String: return describe(active if kind != KEY and devices.has(active) else -1, act).split(" / ")[0]
