extends SceneTree
# Photographs the car on the circuit. -- <out dir> name:s,mode,yaw,height,dist,fov,speed  (mode o = orbit, c/b/k = chase, bonnet, cockpit)
func _initialize() -> void: go()
func go() -> void:
	await process_frame; root.size = Vector2i(1280, 800); var a := OS.get_cmdline_user_args(); var w: World = load("res://src/world.gd").new(); root.add_child(w); var car: Car = load("res://src/car.gd").new(); car.world = w; root.add_child(car); var vis: CarVisual = load("res://src/car_visual.gd").new(); vis.car = car; car.add_child(vis)
	var cam := Camera3D.new(); cam.far = 12000; cam.near = 0.06; root.add_child(cam); var rig: CameraRig = load("res://src/camera_rig.gd").new(); rig.car = car; root.add_child(rig)
	for i in range(1, a.size()):
		var nm := a[i].split(":"); var v := nm[1].split(","); var r := w.at(float(v[0])); var d: Vector3 = r.dir; car.place(Transform3D(Basis.looking_at(d, Vector3.UP), r.pos + r.right * 2.0 + Vector3.UP * 0.05)); car.throttle = 0.0; car.brake = 0.3 if v[1] == "o" else 0.0
		if v.size() > 7: car.steer_in = float(v[7])
		if v[1] == "o": cam.current = true
		else: rig.current = true; rig.mode = {c = 0, b = 1, k = 2}[v[1]]; rig.snap = true; car.linear_velocity = d * float(v[6]); for q in car.wheels: q.omega = float(v[6]) / Car.RADIUS
		for q in (40 if i == 1 else 14):
			if v[1] == "o": var y := deg_to_rad(float(v[2])); var x := car.global_transform; cam.global_position = x * Vector3(sin(y) * float(v[4]), float(v[3]), -cos(y) * float(v[4])); cam.look_at(x * Vector3(0, 0.55, 0)); cam.fov = float(v[5]); RenderingServer.global_shader_parameter_set("cam_pos", cam.global_position)
			await process_frame
		await RenderingServer.frame_post_draw; root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], nm[0]], 0.93)
	quit()
