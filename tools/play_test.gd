extends Node
# Automated look at the real game. Added by play_test.tscn: -- <out dir> <script>, for example "menu@2 timed@0 wait@6 shot:a@0 cam@0 shot:b@1 quit@0"
var game: Node; var ft := PackedFloat32Array(); var measuring := false
func _ready() -> void: OS.set_environment("PONENTE_TEST", "1"); game = load("res://main.tscn").instantiate(); add_child(game); process_mode = PROCESS_MODE_ALWAYS; run.call_deferred()
func _process(dt: float) -> void:
	if measuring: ft.append(dt * 1000.0)
func stat(n: String) -> void:
	var a := ft.duplicate(); a.sort(); var k := a.size()
	if k > 10: print("CPU process %.1f ms physics tick %.1f ms render cpu %.1f gpu %.1f" % [Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, RenderingServer.viewport_get_measured_render_time_cpu(game.view.get_viewport_rid()), RenderingServer.viewport_get_measured_render_time_gpu(game.view.get_viewport_rid())]); print("PERF %s frames %d p5 %.1f median %.1f avg %.1f ms (%.0f fps) p95 %.1f p99 %.1f max %.1f | draws %d tris %d scale %.2f of %s win %s" % [n, k, a[int(k * .05)], a[k / 2], Array(a).reduce(func(x, y): return x + y) / k, 1000.0 * k / Array(a).reduce(func(x, y): return x + y), a[int(k * .95)], a[int(k * .99)], a[-1], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), game.view.scaling_3d_scale, game.view.size, DisplayServer.window_get_size()])
	ft.clear()
func others() -> int:      # other Godot windows would share the GPU and spoil the reading
	var o := []; OS.execute("/bin/sh", ["-c", "ps -Ao comm=,args= | grep -i '[g]odot' | grep -v -e headless -e zsh -e bash | wc -l"], o); return int(o[0]) - 1
func quiet_stat(n: String) -> void:
	for t in 600:
		Engine.max_fps = 5; await get_tree().create_timer(0.4).timeout
		if others() > 0: continue
		Engine.max_fps = 0; await get_tree().create_timer(0.5).timeout; ft.clear(); measuring = true; await get_tree().create_timer(1.6).timeout; measuring = false
		if others() == 0: stat(n); return
	print("PERF ", n, " no quiet moment")
func run() -> void:
	var a := OS.get_cmdline_user_args(); await get_tree().create_timer(1.0).timeout
	for c in a.slice(1):
		var p := c.split("@"); var v := p[0].split(":")
		if p.size() > 1 and float(p[1]) > 0.0: await get_tree().create_timer(float(p[1])).timeout
		match v[0]:
			"shot": await RenderingServer.frame_post_draw; get_viewport().get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], v[1]], 0.93)
			"timed": game.start(true, true)
			"free": game.start(false, true)
			"drive": game.start(true, false)
			"cam": game.rig.mode = int(v[1]); game.rig.snap = true
			"look": game.rig.look = Vector2(float(v[1]), 0)
			"at": game._put(float(v[1]), float(v[2]) if v.size() > 2 else 0.0)
			"vel": game.car.linear_velocity = -game.car.global_basis.z * float(v[1]); game.car.wheels.map(func(w): w.omega = float(v[1]) / Car.RADIUS)
			"page": game.menu.go(v[1])
			"pause": game.pause()
			"key": var e := InputEventKey.new(); e.physical_keycode = OS.find_keycode_from_string(v[1]); e.pressed = v[2] == "1"; Input.parse_input_event(e)
			"opt": game.opt[v[1]] = str_to_var(v[2]); game.apply()
			"perf": measuring = true; ft.clear(); RenderingServer.viewport_set_measure_render_time(game.view.get_viewport_rid(), true)
			"stat": stat(v[1])
			"quiet": await quiet_stat(v[1])
			"hide":
				for m in game.world.get_child(3).get_children():
					if str(m.name).begins_with(v[1]): m.visible = false
			"noshade":
				for m in game.world.get_child(3).get_children():
					if str(m.name).begins_with(v[1]): m.cast_shadow = 0
			"gd":
				var x := Expression.new(); var code := ":".join(v.slice(1))
				if x.parse(code, ["game", "root", "rs"]) != OK: print("ERROR expr ", x.get_error_text())
				else: x.execute([game, game.view, RenderingServer], self)
			"say": print("STATE s %.0f v %.0f km/h gear %d rpm %d beta %.2f lat %.1f lap %.2f best %.2f kind %d" % [game.car.where.get("s", -1), game.car.speed * 3.6, game.car.gear, game.car.rpm, game.car.beta, game.car.where.get("lat", 0), game.lap_t, game.best, Controls.kind])
	print("QUIT"); get_tree().quit()
