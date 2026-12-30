extends SceneTree
# Photographs the world. godot --path . -s tools/photo.gd -- <out dir> name:s,lat,up,yaw,pitch,fov ...
func _initialize() -> void: go()
func go() -> void:
	await process_frame; root.size = Vector2i(1280, 800); var a := OS.get_cmdline_user_args(); var w: World = load("res://src/world.gd").new(); root.add_child(w); var cam := Camera3D.new(); cam.far = 12000; cam.near = 0.1; root.add_child(cam); cam.current = true
	for i in range(1, a.size()):
		var nm := a[i].split(":"); var v := nm[1].split_floats(","); var r := w.at(v[0]); cam.position = r.pos + r.right * v[1] + Vector3.UP * v[2]; var d: Vector3 = r.dir; cam.basis = Basis.looking_at(d) ; cam.basis = Basis(Vector3.UP, deg_to_rad(-v[3])) * cam.basis * Basis(Vector3.RIGHT, deg_to_rad(v[4])); cam.fov = v[5] if v.size() > 5 else 62.0
		RenderingServer.global_shader_parameter_set("cam_pos", cam.position)
		for q in (30 if i == 1 else 8): await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [a[0], nm[0]], 0.92)
	print("draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)); quit()
