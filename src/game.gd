extends Node3D
# Entry point: builds the world, the car and the interface, and runs menu, free drive and timed laps.
enum { MENU, DRIVE, PAUSE }
static var SAVE := "user://test_ponente.cfg" if OS.has_environment("PONENTE_TEST") else "user://ponente.cfg"; const START_BACK := 22.0; const MENU_S := 200.0; const CHECKS := 9; const DS := 20.0
var view: SubViewport; var world: World; var car: Car; var vis: CarVisual; var rig: CameraRig; var fx: Effects; var snd: CarAudio; var hud: Hud; var menu: Menu; var pilot: Autopilot; var state := MENU; var timed := true; var demo := false
var opt := {automatic = true, abs = true, tc = 1, stability = true, steer_help = 0.55, mph = false, camera = 0, fov = 1.0, paint = 0, quality = 1, fullscreen = true, vsync = true, vol_master = 0.9, vol_car = 0.9, vol_tyres = 0.85, vol_world = 0.8, reduce_motion = false, hud = true, show_fps = false}
var best := 0.0; var best_split := PackedFloat32Array(); var lap_t := 0.0; var last_lap := 0.0; var lap_n := 0; var running := false; var split := PackedFloat32Array(); var next_check := 0; var last_s := 0.0; var delta := NAN; var clean := true; var wrong := 0.0; var off_t := 0.0; var fade: ColorRect; var hold_rumble := 0.0; var trig_mode := ""; var top_speed := 0.0
func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS; _load(); CarAudio.setup_buses(); 
	view = SubViewport.new(); view.audio_listener_enable_3d = true; view.render_target_update_mode = SubViewport.UPDATE_ALWAYS; view.handle_input_locally = false; add_child(view); get_tree().root.disable_3d = true
	world = World.new(); world.process_mode = PROCESS_MODE_PAUSABLE; view.add_child(world)
	car = Car.new(); car.world = world; car.process_mode = PROCESS_MODE_PAUSABLE; view.add_child(car); vis = CarVisual.new(); vis.car = car; car.add_child(vis); rig = CameraRig.new(); rig.car = car; view.add_child(rig); rig.current = true
	fx = Effects.new(); fx.car = car; fx.process_mode = PROCESS_MODE_PAUSABLE; view.add_child(fx); snd = CarAudio.new(); snd.car = car; snd.cam = rig; view.add_child(snd); pilot = Autopilot.new(car, world, 0.92)
	var pic := TextureRect.new(); pic.texture = view.get_texture(); pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE; pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); pic.mouse_filter = Control.MOUSE_FILTER_IGNORE; var ui := CanvasLayer.new(); add_child(ui); ui.add_child(pic); hud = Hud.new(); hud.game = self; ui.add_child(hud); menu = Menu.new(); menu.game = self; ui.add_child(menu); fade = ColorRect.new(); fade.color = Color(0, 0, 0, 1); fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT); fade.mouse_filter = Control.MOUSE_FILTER_IGNORE; ui.add_child(fade)
	car.impact.connect(_impact); car.shifted.connect(func(_g, _u): _rumble(0.0, 0.35, 0.05)); Controls.action.connect(_action); Controls.device_changed.connect(_device)
	get_tree().root.focus_exited.connect(_unfocus); get_tree().root.size_changed.connect(func(): Quality.apply(view, world, opt.quality))
	apply(); to_menu()
func _device(n: String) -> void:
	menu.refresh_hint()
	if state == DRIVE: hud.toast(n + " active", 2.0)
func _unfocus() -> void:
	if state == DRIVE and not demo and not OS.has_environment("PONENTE_TEST"): pause()
func _load() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) != OK: return
	for k in opt: opt[k] = c.get_value("options", k, opt[k])
	best = c.get_value("laps", "best", 0.0); best_split = c.get_value("laps", "split", PackedFloat32Array())
func save() -> void:
	var c := ConfigFile.new()
	for k in opt: c.set_value("options", k, opt[k])
	c.set_value("laps", "best", best); c.set_value("laps", "split", best_split); c.save(SAVE)
func apply() -> void:
	car.automatic = opt.automatic; car.abs_on = opt.abs; car.tc_level = opt.tc; car.stability = opt.stability; car.steer_help = opt.steer_help; rig.fov_scale = opt.fov; rig.reduce_motion = opt.reduce_motion; vis.set_paint(opt.paint); vis.wheel_turns = Controls.cfg.wheel_lock
	for v in [["Master", "vol_master"], ["Car", "vol_car"], ["Tyres", "vol_tyres"], ["World", "vol_world"]]: CarAudio.volume(v[0], opt[v[1]])
	Quality.apply(view, world, opt.quality); DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if opt.vsync else DisplayServer.VSYNC_DISABLED)
	if not OS.has_environment("PONENTE_TEST"):
		var m := DisplayServer.WINDOW_MODE_FULLSCREEN if opt.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
		if DisplayServer.window_get_mode() != m: DisplayServer.window_set_mode(m)
func _put(s: float, lat := 0.0) -> void:
	var a := world.at(s); var up: Vector3 = a.right.cross(a.dir).normalized(); car.place(Transform3D(Basis(a.right, up, -a.dir).orthonormalized(), a.pos + a.right * lat + up * 0.05)); car.where = world.locate(car.global_position); car.hint = car.where.i; rig.snap = true; last_s = car.where.s; off_t = 0.0; wrong = 0.0
func flash() -> void: fade.color.a = 1.0
func to_menu() -> void:
	state = MENU; demo = false; get_tree().paused = false; _put(MENU_S, 2.0); fx.clear(); car.frozen = true; rig.mode = CameraRig.ORBIT; rig.orbit_spec = {r = 6.6, a = -0.66, h = 0.95, shift = -1.35}; hud.visible = false; menu.open("main"); snd.quiet = 0.55; flash(); Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
func start(is_timed: bool, auto := false) -> void:
	timed = is_timed; demo = auto; state = DRIVE; get_tree().paused = false; menu.close(); hud.visible = opt.hud; snd.quiet = 0.0; rig.mode = opt.camera; car.frozen = false; restart(); Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
func restart() -> void: _put(world.length - START_BACK, 1.6); fx.clear(); running = false; lap_t = 0.0; lap_n = 0; delta = NAN; next_check = 0; clean = true; top_speed = 0.0; flash(); hud.toast(("Cross the line to start the clock" if timed else "Free drive"), 3.0)
func recover() -> void: var w := world.locate(car.global_position, car.hint); _put(w.s, clampf(w.lat, -2.2, 2.2)); clean = false; flash()
func pause() -> void: state = PAUSE; get_tree().paused = true; menu.open("pause"); hud.visible = false; Input.mouse_mode = Input.MOUSE_MODE_VISIBLE; snd.quiet = 1.0; _quiet_hands()
func resume() -> void: state = DRIVE; get_tree().paused = false; menu.close(); hud.visible = opt.hud; Input.mouse_mode = Input.MOUSE_MODE_HIDDEN; snd.quiet = 0.0
func _action(a: String) -> void:
	if state == PAUSE and a == "pause": resume(); return
	if state != DRIVE:
		if Controls.is_wheel() and a.begins_with("shift"): menu.paddle(1 if a == "shift_up" else -1)
		return
	match a:
		"pause": pause()
		"camera": rig.cycle(); opt.camera = rig.mode; hud.toast(CameraRig.NAMES[rig.mode], 1.2)
		"reset": recover()
		"restart": restart()
		"shift_up": _hand_shift(1)
		"shift_down": _hand_shift(-1)
func _hand_shift(d: int) -> void:
	if demo: return
	car.shift(d)
	if car.automatic: car.auto_hold = 3.0
func _physics_process(dt: float) -> void:
	if state == DRIVE and demo: pilot.drive()
	elif state == DRIVE:
		var c := Controls; var wheel: bool = c.is_wheel(); car.wheel_steer = wheel; car.steer_help = 0.0 if wheel else opt.steer_help; car.steer_in = c.steer; car.throttle = c.throttle; car.brake = c.brake; car.handbrake = c.handbrake; car.clutch = c.clutch; car.manual_clutch = c.has_clutch and not opt.automatic
		if c.h_gear != -99 and not opt.automatic and (c.clutch > 0.55 or not car.manual_clutch or c.h_gear == 0) and car.gear != c.h_gear: car.set_gear(c.h_gear)
		rig.look = c.look
	elif state == MENU: car.throttle = 0.0; car.steer_in = 0.38; car.wheel_steer = true; car.steer = lerpf(car.steer, 0.2, dt)
	if state == DRIVE: _lap(dt); _hands(dt)
func _lap(dt: float) -> void:
	if car.where.is_empty(): return
	var s: float = car.where.s; var ds := s - last_s; var L := world.length
	if ds < -L * 0.5: ds += L
	elif ds > L * 0.5: ds -= L
	if running: lap_t += dt
	top_speed = maxf(top_speed, car.speed); wrong = wrong + dt if ds < -0.02 and car.fwd_speed > 4.0 else maxf(wrong - dt * 3.0, 0.0); off_t = off_t + dt if absf(car.where.lat) > 9.0 or car.global_basis.y.y < 0.25 else 0.0
	if car.global_position.y < 0.2 or (car.global_basis.y.y < 0.25 and off_t > 2.5) or absf(car.where.dy) > 25.0: recover(); return
	if last_s > L * 0.9 and s < L * 0.1 and ds > 0.0:
		var over := s / maxf(car.speed, 1.0)
		if running and next_check >= CHECKS: _finish(lap_t - over)
		running = true; lap_t = over; lap_n += 1; next_check = 1; split = PackedFloat32Array(); split.resize(int(L / DS) + 1); split.fill(-1.0); clean = true; delta = NAN
	elif running:
		if next_check < CHECKS and s > L * next_check / CHECKS and s < L * (next_check + 1) / CHECKS: next_check += 1
		var i := int(s / DS)
		if i < split.size() and split[i] < 0.0 and ds > 0.0:
			split[i] = lap_t
			if best_split.size() == split.size() and best_split[i] > 0.0: delta = lap_t - best_split[i]
	last_s = s
func _finish(t: float) -> void:
	last_lap = t; var first := best <= 0.0
	if demo or not timed: hud.toast("Lap " + Hud.clock(t), 4.0); return
	if first or t < best: hud.banner("New best lap" if not first else "First lap set", Hud.clock(t), "" if first else "%.3f faster" % (best - t)); best = t; best_split = split.duplicate(); snd.play(load("res://assets/audio/lap.wav"), 0.55); save()
	else: hud.banner("Lap time", Hud.clock(t), "+%.3f to best" % (t - best))
func _impact(s: float, _p: Vector3, _k: String) -> void: rig.bump(clampf(s * 0.16, 0.0, 0.9)); _rumble(clampf(s * 0.22, 0.1, 1.0), clampf(s * 0.16, 0.1, 1.0), 0.22)
# vibration, adaptive triggers and wheel force
func _rumble(strong: float, weak: float, t: float) -> void:
	if state == DRIVE and not demo and Controls.kind == Controls.PAD and Controls.active >= 0 and Controls.cfg.rumble > 0.0: Input.start_joy_vibration(Controls.active, clampf(weak * Controls.cfg.rumble, 0, 1), clampf(strong * Controls.cfg.rumble, 0, 1), t); hold_rumble = maxf(hold_rumble, t)
func _quiet_hands() -> void:
	for d in Controls.devices: Input.stop_joy_vibration(d)
	if Controls.force: Controls.force.call("set_force", 0.0, 0.0); Controls.force.call("trigger", 0, 0, 0.0, 0.0, 0.0); Controls.force.call("trigger", 1, 0, 0.0, 0.0, 0.0)
func _hands(dt: float) -> void:
	if demo: return
	hold_rumble = maxf(hold_rumble - dt, 0.0); var w := car.wheels; var rear := maxf(w[2].scrub, w[3].scrub); var front := maxf(w[0].scrub, w[1].scrub); var rough := 0.0
	for q in w:
		if q.hit and q.surf != "road" and q.surf != "solid": rough += 0.16
	rough *= clampf(car.speed / 9.0, 0.0, 1.0)
	if hold_rumble <= 0.0 and car.tick % 6 == 0:
		var strong := clampf(rough + clampf((rear - 2.0) * 0.035, 0.0, 0.45) + car.road_buzz * 0.16, 0.0, 1.0); var weak := clampf(clampf((front - 1.0) * 0.06, 0.0, 0.5) + (0.35 if car.limiter > 0.0 else 0.0) + (0.30 if car.abs_active and car.tick % 12 == 0 else 0.0) + car.road_buzz * 0.10, 0.0, 1.0)
		if strong + weak > 0.03: _rumble(strong, weak, 0.075); hold_rumble = 0.0
	var f: Object = Controls.force
	if f == null: return
	if Controls.is_wheel():
		var c: Dictionary = Controls.cfg; var fr := clampf(car.rack * float(c.ffb) * 1.25, -1.0, 1.0); fr += sin(car.tick * 0.9) * clampf(car.road_buzz * 0.10 + rough * 0.20, 0.0, 0.30) * float(c.ffb_road); fr -= clampf(Controls.steer * 0.9, -0.25, 0.25) * clampf(1.0 - car.speed / 4.0, 0.0, 1.0) * float(c.ffb) * 0.35
		f.call("set_force", clampf(fr, -1.0, 1.0) * (-1.0 if c.ffb_invert else 1.0), float(c.ffb_damper) * clampf(1.0 - car.speed / 50.0, 0.25, 1.0)); if car.tick % 8 == 0: f.call("set_leds", clampf((car.rpm / Car.REDLINE - 0.62) / 0.36, 0.0, 1.0))
	elif Controls.kind == Controls.PAD and car.tick % 5 == 0:
		var k: float = Controls.cfg.triggers
		if k <= 0.0: return
		if car.abs_active: f.call("trigger", 0, 3, 0.15, 0.55 * k, 0.12)
		else: f.call("trigger", 0, 1, 0.12, clampf(0.25 + car.brake * 0.35, 0.0, 0.7) * k, 0.0)
		if car.tc_cut > 0.05: f.call("trigger", 1, 3, 0.2, clampf(car.tc_cut + 0.2, 0.0, 0.6) * k, 0.15)
		else: f.call("trigger", 1, 1, 0.05, 0.12 * k, 0.0)
func _process(dt: float) -> void:
	var inside := rig.mode == CameraRig.COCKPIT; vis.gauge.set_process(inside); vis.gauge_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if inside else SubViewport.UPDATE_DISABLED
	if state == DRIVE and opt.vsync: Quality.guard(view, dt)
	fade.color.a = move_toward(fade.color.a, 0.0, dt * 2.6)
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST: _quiet_hands(); save(); Controls.save_cfg()
