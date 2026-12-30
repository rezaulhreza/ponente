extends Node
# Drives the real game without a window: input devices, remapping, gearbox modes, collisions, recovery and a full timed lap.
# PONENTE_TEST=1 godot --headless --fixed-fps 120 --path . res://tools/rules_test.tscn -- input|crash|lap
var game: Node; var bad := 0; var car: Car
func ok(c: bool, s: String) -> void: print("ok   " if c else "FAIL ", s); bad += 0 if c else 1
func wait(n: int) -> void:
	for i in n: await get_tree().physics_frame
func axis(d: int, a: int, v: float) -> void: var e := InputEventJoypadMotion.new(); e.device = d; e.axis = a; e.axis_value = v; Input.parse_input_event(e)
func btn(d: int, b: int, on: bool) -> void: var e := InputEventJoypadButton.new(); e.device = d; e.button_index = b; e.pressed = on; Input.parse_input_event(e)
func plug(d: int, n: String, vid: int, wheel: bool) -> void:
	Controls.devices[d] = {name = n, wheel = wheel, id = "t%d" % d, vid = vid, pid = 0, mapped = not wheel}; Controls.binds["t%d" % d] = Controls._defaults(d); Controls._switch(Controls.WHEEL if wheel else Controls.PAD, d)
func _ready() -> void:
	DirAccess.remove_absolute("user://test_ponente.cfg"); DirAccess.remove_absolute("user://test_controls.cfg"); Controls.binds = {kb = Controls.KEYS.duplicate(true)}; game = load("res://main.tscn").instantiate(); add_child(game); car = game.car; run.call_deferred()
func run() -> void:
	await wait(30); var m := OS.get_cmdline_user_args()[0]
	if m == "input": await _input_devices()
	elif m == "crash": await _crash()
	else: await _lap()
	print("RESULT %s: %s" % [m, "all passed" if bad == 0 else "%d failed" % bad]); get_tree().quit(bad)
func _input_devices() -> void:
	ok(game.state == 0 and game.menu.visible, "starts in the menu"); game.start(true); await wait(60); ok(car.speed < 0.3, "waits on the grid")
	plug(0, "DualSense Wireless Controller", 0x054c, false); axis(0, 5, 1.0); await wait(240); ok(car.throttle > 0.95 and car.speed > 10.0, "R2 accelerates: %.0f km/h" % (car.speed * 3.6)); axis(0, 5, 0.5); await wait(3); ok(absf(car.throttle - 0.48) < 0.05, "throttle is analogue: %.2f" % car.throttle)
	axis(0, 0, 0.5); await wait(3); var half: float = Controls.steer; axis(0, 0, 1.0); await wait(3); ok(half > 0.1 and half < 0.5 and Controls.steer > 0.98, "stick steering is progressive: %.2f then %.2f" % [half, Controls.steer]); axis(0, 0, 0.0); axis(0, 5, 0.0); axis(0, 4, 1.0); await wait(200); ok(car.speed < 1.0 or car.gear == -1, "L2 brakes"); axis(0, 4, 0.0)
	var g0 := car.gear; game.restart(); axis(0, 5, 0.6); await wait(200); g0 = car.gear; btn(0, 10, true); await wait(30); btn(0, 10, false); ok(car.gear == g0 + 1, "R1 changes up %d to %d" % [g0, car.gear]); btn(0, 9, true); await wait(40); btn(0, 9, false); ok(car.gear == g0, "L1 changes down")
	btn(0, 0, true); await wait(4); ok(car.handbrake > 0.9, "Cross pulls the handbrake"); btn(0, 0, false); var c0: int = game.rig.mode; btn(0, 1, true); await wait(4); btn(0, 1, false); ok(game.rig.mode == (c0 + 1) % 3, "Circle changes camera"); axis(0, 2, 1.0); await wait(4); ok(game.rig.look.x > 0.9, "right stick looks around"); axis(0, 2, 0.0); axis(0, 5, 0.0); btn(0, 3, true); await wait(6); btn(0, 3, false); ok(car.speed < 1.0, "Triangle returns the car to the road")
	btn(0, 6, true); await wait(4); btn(0, 6, false); ok(game.state == 2 and get_tree().paused, "Options pauses"); await wait(3); btn(0, 6, true); await wait(4); btn(0, 6, false); ok(game.state == 1, "Options continues")
	Controls.capture("camera"); btn(0, 2, true); await wait(3); btn(0, 2, false); ok(Controls.table(0).camera == [["b", 2]], "a control can be remapped"); await wait(3)
	# wheel, pedals and H-pattern shifter at the same time as the pad
	plug(1, "G29 Driving Force Racing Wheel", 0x046d, true); game.opt.automatic = false; game.apply(); axis(1, 2, 0.98); axis(1, 3, 0.98); axis(1, 1, 0.98); axis(1, 0, 0.3); await wait(4); ok(Controls.is_wheel() and car.wheel_steer, "wheel takes over"); ok(car.throttle < 0.02 and car.brake < 0.02 and car.clutch < 0.02, "pedals rest at zero"); ok(car.steer_help == 0.0, "no steering help with a wheel"); ok(absf(car.steer - 0.3 * Car.MAX_STEER) < 0.01, "steering is direct: %.3f rad" % car.steer)
	Controls.cfg.wheel_lock = 450.0; await wait(3); ok(absf(Controls.steer - 0.6) < 0.01, "rotation setting changes the ratio"); Controls.cfg.wheel_lock = 900.0; axis(1, 0, 0.0)
	axis(1, 1, -1.0); await wait(4); ok(car.clutch > 0.98 and car.manual_clutch, "clutch pedal is independent"); btn(1, 12, true); await wait(20); ok(car.gear == 1, "H-shifter selects first"); axis(1, 2, 0.2)
	for i in 60: axis(1, 1, lerpf(-1.0, 1.0, i / 59.0)); await wait(2)
	await wait(240); ok(car.speed > 4.0, "pulls away on the clutch: %.0f km/h, %.0f rpm" % [car.speed * 3.6, car.rpm]); btn(1, 12, false); await wait(14); ok(car.gear == 0, "lever between gates is neutral"); axis(1, 1, -1.0); await wait(3); btn(1, 13, true); await wait(24); axis(1, 1, 1.0); await wait(60); ok(car.gear == 2, "H-shifter selects second")
	axis(1, 2, 1.0); axis(1, 3, -1.0); await wait(300); ok(car.stalled or car.speed < 1.0, "stops without the clutch, stalled: %s" % car.stalled); axis(1, 3, 1.0)
	axis(0, 0, 0.9); await wait(4); ok(not Controls.is_wheel(), "moving the pad takes over from the wheel"); axis(0, 0, 0.0); axis(1, 0, 0.4); await wait(4); ok(Controls.is_wheel(), "turning the wheel takes it back"); Controls._joy(1, false); await wait(3); ok(not Controls.is_wheel(), "unplugging the wheel falls back")
func _crash() -> void:
	Controls.set_physics_process(false); game.start(true); await wait(10); var lat := 0.0
	for q in [[330.0, -1.0, 0.55, 25.0], [330.0, -1.0, 0.12, 45.0], [1750.0, 1.0, 0.35, 28.0], [2600.0, -1.0, 0.4, 30.0], [3600.0, 1.0, 0.4, 30.0]]:
		var a: Dictionary = game.world.at(q[0]); game._put(q[0]); await wait(5); var d: Vector3 = (a.dir + a.right * q[1] * q[2]).normalized(); car.place(Transform3D(Basis.looking_at(d, Vector3.UP), a.pos + Vector3.UP * 0.1)); car.linear_velocity = d * q[3]; car.wheels.map(func(w): w.omega = q[3] / Car.RADIUS); var peak := 0.0; var hits := [0]; var f := func(_s, _p, _k): hits[0] += 1
		car.impact.connect(f); var e0 := car.speed; var fast := 0.0
		for i in 360: await get_tree().physics_frame; peak = maxf(peak, absf(car.angular_velocity.y)); fast = maxf(fast, car.speed)
		car.impact.disconnect(f); lat = absf(game.world.locate(car.global_position).lat); ok(fast < q[3] * 1.12 and car.global_position.is_finite() and car.global_position.y > -1.0, "hit at s %.0f, %.0f km/h, angle %.0f deg: %d impacts, ends %.0f km/h, %.1f m from centre, upright %.2f, spin %.1f rad/s" % [q[0], q[3] * 3.6, rad_to_deg(atan(q[2])), hits[0], car.speed * 3.6, lat, car.global_basis.y.y, peak])
	game._put(330.0); await wait(5); car.global_position += Vector3(0, 6, 0); car.rotate_z(PI); await wait(900); ok(car.global_basis.y.y > 0.8 and absf(car.where.lat) < 6.0, "an upside-down car returns to the road by itself")
	game._put(330.0); await wait(5); car.place(Transform3D(Basis.IDENTITY, Vector3(-900, 2.0, 0))); await wait(400); ok(car.global_position.y > 1.0 and absf(car.where.lat) < 6.0, "a car in the sea returns to the road: lat %.1f" % car.where.lat)
func _lap() -> void:
	Controls.set_physics_process(false); Controls.kind = Controls.WHEEL; game.start(true); var saw_delta := false
	for lap in 2:
		var n: int = game.lap_n; var t := 0
		while game.lap_n <= n + (1 if lap == 0 else 0) and t < 120 * 200:
			game.pilot.drive(); Controls.throttle = car.throttle; Controls.brake = car.brake; Controls.steer = car.steer_in; Controls.handbrake = car.handbrake; await get_tree().physics_frame; t += 1
			if t % 1800 == 0: print("     t %d s %.0f v %.0f lat %.1f lap_n %d check %d time %.1f gear %d wrong %.1f off %.1f" % [t / 120, car.where.s, car.speed * 3.6, car.where.lat, game.lap_n, game.next_check, game.lap_t, car.gear, game.wrong, game.off_t])
			if lap == 1 and not is_nan(game.delta): saw_delta = true
		print("     lap %d %.3f best %.3f" % [lap + 1, game.last_lap, game.best])
	ok(game.best > 100.0 and game.best < 170.0, "a full lap is timed: %.3f s" % game.best); ok(saw_delta, "live difference to the best lap appears"); ok(game.hud.ban_t > 0.0, "lap banner shows")
	var c := ConfigFile.new(); c.load("user://test_ponente.cfg"); ok(absf(float(c.get_value("laps", "best", 0.0)) - game.best) < 0.001, "best lap is saved")
	game.restart(); await wait(20); ok(not game.running and game.lap_t == 0.0 and car.speed < 1.0, "restart is immediate")
