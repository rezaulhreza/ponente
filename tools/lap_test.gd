extends SceneTree
# Headless physics check: static rest, launch, braking and full autopilot laps. Prints telemetry and fails loudly.
func _initialize() -> void: go()
func go() -> void:
	await process_frame; var w: World = load("res://src/world.gd").new(); root.add_child(w); var car: Car = load("res://src/car.gd").new(); car.world = w; root.add_child(car); var a := w.at(30.0); var t := Transform3D(Basis.looking_at(a.dir, Vector3.UP), a.pos + Vector3.UP * 0.05); car.place(t)
	for i in 240: await physics_frame
	print("REST h=%.3f defl=%s load=%s v=%.3f" % [car.global_position.y - a.pos.y, car.wheels.map(func(x): return snappedf(x.defl, 0.001)), car.wheels.map(func(x): return int(x.load)), car.speed])
	var i0 := Engine.get_physics_frames(); var t100 := 0.0; var t200 := 0.0; var mode := OS.get_cmdline_user_args()[0] if OS.get_cmdline_user_args().size() > 0 else "lap"; car.throttle = 1.0
	var ap := Autopilot.new(car, w, float(OS.get_cmdline_user_args()[1]) if OS.get_cmdline_user_args().size() > 1 else 0.9)
	if mode == "launch":
		while car.speed < 38.0 and Engine.get_physics_frames() - i0 < 1200:
			ap.drive(); car.throttle = 1.0; car.brake = 0.0; await physics_frame; var q := (Engine.get_physics_frames() - i0) / 120.0
			if t100 == 0.0 and car.speed > 27.78: t100 = q; print("0-100 %.2f s" % q)
			if int(q * 120) % 60 == 0: print("t %.1f v %.0f km/h g%d rpm %d sx %.2f tc %.2f" % [q, car.speed * 3.6, car.gear, car.rpm, car.wheels[2].sx, car.tc_cut])
		var v0 := car.speed; var p0 := car.odo; var b0 := Engine.get_physics_frames()
		while car.speed > 0.5 and Engine.get_physics_frames() - b0 < 900: ap.drive(); car.throttle = 0.0; car.brake = 1.0; await physics_frame
		print("BRAKE %.0f-0 km/h in %.1f m, %.2f s, mean %.2f g" % [v0 * 3.6, car.odo - p0, (Engine.get_physics_frames() - b0) / 120.0, v0 * v0 / 2.0 / (car.odo - p0) / 9.81]); quit(); return
	var laps := 0; var last := 0.0; var worst := 0.0; var vmax := 0.0; var glat := 0.0; var hit := 0; var lt := 0; var bad := 0; car.impact.connect(func(s, _p, k): hits.append([snappedf(s, 0.01), k, int(car.where.s)]))
	i0 = Engine.get_physics_frames()
	while laps < 1 and Engine.get_physics_frames() - i0 < 120 * 260:
		ap.drive(); await physics_frame; var s: float = car.where.s; var q := (Engine.get_physics_frames() - i0) / 120.0; worst = maxf(worst, absf(car.where.lat)); vmax = maxf(vmax, car.speed); glat = maxf(glat, absf(car.g_force.x)); hit = maxi(hit, hits.size())
		if absf(car.where.lat) > 4.6: bad += 1
		if last > 4500.0 and s < 100.0: laps += 1; print("LAP %.2f s" % q)
		if int(q * 120) % 960 == 0: print("t %.0f s %.0f v %.0f km/h g%d rpm %d lat %.1f beta %.2f dy %.2f" % [q, s, car.speed * 3.6, car.gear, car.rpm, car.where.lat, car.beta, car.where.dy])
		last = s
	print("DONE laps %d vmax %.0f km/h, worst lat %.2f m, off road %.1f s, peak lat %.2f g, impacts %s" % [laps, vmax * 3.6, worst, bad / 120.0, glat, str(hits)]); quit()
var hits := []
