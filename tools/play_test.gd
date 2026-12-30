extends Node
# Automated look at the real game. Added by play_test.tscn: -- <out dir> <script>, for example "menu@2 timed@0 wait@6 shot:a@0 cam@0 shot:b@1 quit@0"
var game: Node; var ft := PackedFloat32Array(); var gt := PackedFloat32Array(); var measuring := false
func _ready() -> void: OS.set_environment("PONENTE_TEST", "1"); game = load("res://main.tscn").instantiate(); add_child(game); RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), true); process_mode = PROCESS_MODE_ALWAYS; run.call_deferred()
func _process(dt: float) -> void:
	if measuring: ft.append(dt * 1000.0); gt.append(RenderingServer.viewport_get_measured_render_time_gpu(get_viewport().get_viewport_rid()))
func stat(n: String) -> void:
	var a := ft.duplicate(); a.sort(); var g := gt.duplicate(); g.sort(); var k := a.size()
	if k > 10: print("PERF %s frames %d avg %.1f ms (%.0f fps) p95 %.1f p99 %.1f max %.1f | gpu median %.1f p95 %.1f | draws %d tris %d scale %.2f win %s" % [n, k, Array(a).reduce(func(x, y): return x + y) / k, 1000.0 * k / Array(a).reduce(func(x, y): return x + y), a[int(k * .95)], a[int(k * .99)], a[-1], g[k / 2], g[int(k * .95)], RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), get_viewport().scaling_3d_scale, DisplayServer.window_get_size()])
	ft.clear(); gt.clear()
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
			"perf": measuring = true; ft.clear(); gt.clear()
			"stat": stat(v[1])
			"say": print("STATE s %.0f v %.0f km/h gear %d rpm %d beta %.2f lat %.1f lap %.2f best %.2f kind %d" % [game.car.where.get("s", -1), game.car.speed * 3.6, game.car.gear, game.car.rpm, game.car.beta, game.car.where.get("lat", 0), game.lap_t, game.best, Controls.kind])
	print("QUIT"); get_tree().quit()
