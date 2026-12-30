extends SceneTree
# Assembles world/*.bin and the Blender GLBs into res://world/scene/*.scn.  godot --path . -s tools/build_world.gd
var info: Dictionary; var foliage: Dictionary = {}; var rocks: Dictionary = {}
func _initialize() -> void: go()
func save(n: Node3D, name_: String) -> void:
	for c in n.find_children("*", "", true, false): c.owner = n
	var p := PackedScene.new(); p.pack(n); var e := ResourceSaver.save(p, "res://world/scene/%s.scn" % name_, ResourceSaver.FLAG_COMPRESS)
	print(name_, " err ", e, " nodes ", n.find_children("*", "", true, false).size()); n.free()
func meshes_of(path: String) -> Dictionary:
	var r := {}; var s: Node = load(path).instantiate()
	for m in s.find_children("*", "MeshInstance3D", true, false): r[String(m.name)] = m.mesh
	s.free(); return r
func arr(b: PackedByteArray, off: int, n: int) -> PackedByteArray: return b.slice(off, off + n)
func go() -> void:
	var t0 := Time.get_ticks_msec(); DirAccess.make_dir_recursive_absolute("res://world/scene")
	info = JSON.parse_string(FileAccess.get_file_as_string("res://world/world.json")); var idx: Array = JSON.parse_string(FileAccess.get_file_as_string("res://world/mesh.json")); var blob := FileAccess.get_file_as_bytes("res://world/mesh.bin")
	var tmat := Mats.terrain(); var fmat := Mats.terrain(true); var hmat := Mats.terrain(false, true); var rmat := Mats.road(info.length)
	var terrain := Node3D.new(); terrain.name = "Terrain"; var road := Node3D.new(); road.name = "Road"; var col := Node3D.new(); col.name = "Collision"
	var bodies := {}
	for k in ["terrain", "road", "col_stone", "col_steel", "solid", "tree"]:
		var b := StaticBody3D.new(); b.name = k; b.collision_layer = 1 if k in ["terrain", "road"] else 2; b.collision_mask = 0; b.set_meta("surf", k); var pm := PhysicsMaterial.new(); pm.friction = 0.35 if k == "col_steel" else 0.55; pm.bounce = 0.08; b.physics_material_override = pm; col.add_child(b); bodies[k] = b
	for e in idx:
		var o: int = e.off; var nv: int = e.nv; var ni: int = e.ni; var a := []; a.resize(Mesh.ARRAY_MAX)
		var P := arr(blob, o, nv * 12).to_vector3_array(); o += nv * 12; var NR := arr(blob, o, nv * 12).to_vector3_array(); o += nv * 12; var ix := arr(blob, o, ni * 4).to_int32_array(); o += ni * 4
		if String(e.kind).begins_with("col_") or e.kind == "road":
			var f := PackedVector3Array(); f.resize(ni)
			for i in ni: f[i] = P[ix[i]]
			var cs := CollisionShape3D.new(); var sh := ConcavePolygonShape3D.new(); sh.set_faces(f); sh.backface_collision = e.kind != "road"; cs.shape = sh; cs.name = e.name; bodies[e.kind].add_child(cs)
			if e.kind != "road": continue
		a[Mesh.ARRAY_VERTEX] = P; a[Mesh.ARRAY_NORMAL] = NR; a[Mesh.ARRAY_INDEX] = ix
		if e.uv: a[Mesh.ARRAY_TEX_UV] = arr(blob, o, nv * 8).to_vector2_array(); o += nv * 8
		if e.col: a[Mesh.ARRAY_COLOR] = arr(blob, o, nv * 16).to_color_array(); o += nv * 16
		if e.tan: a[Mesh.ARRAY_TANGENT] = arr(blob, o, nv * 16).to_float32_array(); o += nv * 16
		var m := ArrayMesh.new(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {}, 0 if e.kind != "terrain" else Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES)
		var mi := MeshInstance3D.new(); mi.mesh = m; mi.name = e.name
		if e.kind == "terrain":
			mi.material_override = tmat; mi.visibility_range_begin = e.lo; mi.visibility_range_end = e.hi; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if e.lo < 330 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; terrain.add_child(mi)
		elif e.kind == "far": mi.material_override = fmat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; terrain.add_child(mi)
		else: mi.material_override = rmat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; road.add_child(mi)
	# height field, with holes at the tunnel mouths
	var N: int = info.N; var hd := FileAccess.get_file_as_bytes("res://world/height.bin").to_float32_array(); var hole := FileAccess.get_file_as_bytes("res://world/hole.bin"); var holes := 0; var mouths: Array[Vector2] = []
	for i in hole.size():
		if hole[i]:
			for b in 8:
				if hole[i] & (128 >> b): var q := i * 8 + b; if q < hd.size(): hd[q] = NAN; holes += 1; mouths.append(Vector2(q % N, q / N) * (2048.0 / (N - 1)) - Vector2(1024, 1024))
	var hs := HeightMapShape3D.new(); hs.map_width = N; hs.map_depth = N; hs.map_data = hd; var hc := CollisionShape3D.new(); hc.shape = hs; hc.name = "height"; bodies.terrain.add_child(hc); print("holes ", holes)
	var cut := 0
	for mi: MeshInstance3D in terrain.get_children():
		if mi.material_override != tmat: continue
		var bb := mi.mesh.get_aabb().grow(4.0); var re := Rect2(bb.position.x, bb.position.z, bb.size.x, bb.size.z)
		for h in mouths:
			if re.has_point(h): mi.material_override = hmat; cut += 1; break
	print("tiles with tunnel mouths ", cut, " of ", terrain.get_child_count())
	save(terrain, "terrain"); save(road, "road")
	# ---- Blender props
	var props := Node3D.new(); props.name = "Props"
	for f in ["architecture", "village"]:
		var s: Node3D = load("res://assets/models/%s.glb" % f).instantiate()
		for m: MeshInstance3D in s.find_children("*", "MeshInstance3D", true, false):
			var mi := MeshInstance3D.new(); mi.name = m.name; mi.mesh = m.mesh; mi.transform = m.transform; var tun := String(m.name).begins_with("tunnel")
			for i in m.mesh.get_surface_count(): mi.set_surface_override_material(i, Mats.by_name(m.mesh.surface_get_material(i).resource_name, tun))
			if f == "village": mi.lod_bias = 0.7
			elif String(m.name).begins_with("rail") or String(m.name).begins_with("parapet"): mi.visibility_range_end = 900.0
			props.add_child(mi)
			var nm := String(m.name)
			if nm.begins_with("house") or nm.begins_with("keeper") or nm.begins_with("campanile") or nm.begins_with("light") or nm.begins_with("tunnel") or nm.begins_with("portal") or nm.begins_with("gantry") or nm.begins_with("stonebridge") or nm == "viaduct":
				var cs := CollisionShape3D.new(); cs.shape = m.mesh.create_trimesh_shape(); (cs.shape as ConcavePolygonShape3D).backface_collision = true; cs.transform = m.transform; cs.name = nm; bodies.solid.add_child(cs)
		s.free()
	save(props, "props")
	# ---- scattered instances
	foliage = meshes_of("res://assets/models/foliage.glb"); rocks = meshes_of("res://assets/models/rocks.glb"); print(foliage.keys().size(), " foliage meshes ", rocks.keys())
	var road_a := FileAccess.get_file_as_bytes("res://world/road.bin").to_float32_array(); var nc := int(info.cols); var nr := int(info.n)
	var veg := Node3D.new(); veg.name = "Vegetation"
	var leafp := {alb = load("res://assets/foliage/foliage_a.png"), nrm = load("res://assets/foliage/foliage_n.png"), light_map = load("res://world/light.png")}
	var tints := {pine = [Color(1.05, 1.22, 0.80), Color(1.38, 1.42, 0.95), 0.7], oak = [Color(0.98, 1.08, 0.92), Color(1.3, 1.32, 1.1), 0.9], cypress = [Color(0.50, 0.60, 0.40), Color(0.64, 0.70, 0.44), 0.4], shrub = [Color(0.86, 0.90, 0.60), Color(1.25, 1.08, 0.72), 0.8], grass = [Color(0.95, 1.08, 0.62), Color(1.30, 1.28, 0.80), 1.0]}
	for kind in ["pine", "oak", "cypress", "shrub", "grass"]:
		var d := FileAccess.get_file_as_bytes("res://world/use_%s.bin" % kind).to_float32_array(); var cnt := d.size() / 6; var nvar: int = {pine = 3, oak = 2, cypress = 2, shrub = 6, grass = 2}[kind]
		var lods: Array = {pine = [[0, 0, 75, 64], [1, 75, 230, 128], [2, 230, 4000, 512]], oak = [[0, 0, 65, 64], [1, 65, 200, 128], [2, 200, 4000, 512]], cypress = [[0, 0, 70, 128], [1, 70, 220, 128], [2, 220, 4000, 512]], shrub = [[0, 0, 55, 64], [1, 55, 330, 128]], grass = [[0, 0, 62, 32]]}[kind]
		for L in lods:
			var cells := {}
			for i in cnt:
				var x := d[i * 6]; var z := d[i * 6 + 2]; var v := int(d[i * 6 + 5] * 997.0) % nvar; var key := Vector3i(int(floor(x / L[3])), v, int(floor(z / L[3])))
				if not cells.has(key): cells[key] = PackedInt32Array()
				cells[key].append(i)
			var lm := Mats.shader_mat("foliage", leafp.merged({lo = L[1], hi = L[2], tint_a = tints[kind][0], tint_b = tints[kind][1], trans = tints[kind][2], sway = 1.0 if kind != "grass" else 0.8, ground_blend = 10.0 if kind in ["grass"] or (kind == "shrub" and L[0] == 1) else 0.0}))
			var bm := Mats.shader_mat("bark", {alb = Mats.tex("pine_bark_d"), nrm = Mats.tex("pine_bark_n"), light_map = leafp.light_map, lo = L[1], hi = L[2], tint = Color(0.86, 0.80, 0.76) if kind == "pine" else Color(0.72, 0.68, 0.62)})
			var over := {}
			for v in nvar:
				var src: Mesh = foliage["%s%d_LOD%d" % [kind, v, L[0]]]; var m2: ArrayMesh = src.duplicate()
				for si in m2.get_surface_count(): m2.surface_set_material(si, bm if src.surface_get_material(si).resource_name == "bark" else lm)
				over[v] = m2
			for key in cells:
				var ids: PackedInt32Array = cells[key]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_custom_data = true; mm.mesh = over[key.y]; mm.instance_count = ids.size(); var org := Vector3((key.x + 0.5) * L[3], d[ids[0] * 6 + 1], (key.z + 0.5) * L[3])
				for j in ids.size():
					var q := ids[j] * 6; var s_ := d[q + 4]; var b := Basis(Vector3.UP, d[q + 3]).scaled(Vector3(s_, s_ * (0.92 + 0.16 * fmod(d[q + 5] * 13.7, 1.0)), s_)); mm.set_instance_transform(j, Transform3D(b, Vector3(d[q], d[q + 1], d[q + 2]) - org)); mm.set_instance_custom_data(j, Color(d[q + 5], 0, 0, 0))
				var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = org; mi.name = "%s_%d_%d_%d_%d" % [kind, L[0], key.y, key.x, key.z]; var rad: float = L[3] * 0.72 + 12.0
				if L[2] < 3000: mi.visibility_range_end = L[2] + rad
				if L[1] > rad: mi.visibility_range_begin = L[1] - rad
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if kind != "grass" and L[0] < 2 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				veg.add_child(mi)
		if kind in ["pine", "oak", "cypress"]:
			var n := 0
			for i in cnt:
				var p := Vector3(d[i * 6], d[i * 6 + 1], d[i * 6 + 2]); var best := 1e9
				for r in range(0, nr, 4): best = min(best, Vector2(road_a[r * nc] - p.x, road_a[r * nc + 2] - p.z).length_squared())
				if best < 32.0 * 32.0: var cs := CollisionShape3D.new(); var cy := CylinderShape3D.new(); cy.radius = 0.32 * d[i * 6 + 4]; cy.height = 5.0; cs.shape = cy; cs.position = p + Vector3(0, 2.0, 0); cs.name = "%s%d" % [kind, n]; bodies.tree.add_child(cs); n += 1
			print(kind, " trunks ", n)
	# ---- scanned rocks and cliff faces
	for kind in ["rock", "cliff"]:
		var d := FileAccess.get_file_as_bytes("res://world/use_%s.bin" % kind).to_float32_array(); var cells := {}
		for i in d.size() / 6:
			var v := int(d[i * 6 + 5] * 997.0) % 3; var key := Vector3i(int(floor(d[i * 6] / 96.0)), v, int(floor(d[i * 6 + 2] / 96.0)))
			if not cells.has(key): cells[key] = PackedInt32Array()
			cells[key].append(i)
		var over := {}
		for v in 3:
			var src: Mesh = rocks["%s%d" % [kind, v]]; var o: BaseMaterial3D = src.surface_get_material(0); var arm: Texture2D = o.roughness_texture
			var sm: StandardMaterial3D = o.duplicate(); sm.albedo_color = Color(1.0, 0.95, 0.86) if v != 0 else Color(1.15, 1.02, 0.86); sm.metallic = 0.0; sm.metallic_texture = null; sm.metallic_specular = 0.3; var m2: ArrayMesh = src.duplicate(); m2.surface_set_material(0, sm); over[v] = m2
		for key in cells:
			var ids: PackedInt32Array = cells[key]; var mm := MultiMesh.new(); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.mesh = over[key.y]; mm.instance_count = ids.size(); var org := Vector3((key.x + 0.5) * 96.0, d[ids[0] * 6 + 1], (key.z + 0.5) * 96.0)
			for j in ids.size():
				var q := ids[j] * 6; var s_ := d[q + 4]; if kind == "cliff" and key.y == 2: s_ *= 0.45
				if kind == "cliff" and key.y == 1: s_ *= 1.5
				var b := Basis(Vector3.UP, d[q + 3]); if kind == "rock": b = b * Basis(Vector3(1, 0, 0.4).normalized(), (d[q + 5] - 0.5) * 0.7)
				mm.set_instance_transform(j, Transform3D(b.scaled(Vector3.ONE * s_), Vector3(d[q], d[q + 1], d[q + 2]) - org))
			var mi := MultiMeshInstance3D.new(); mi.multimesh = mm; mi.position = org; mi.name = "%s_%d_%d_%d" % [kind, key.y, key.x, key.z]; mi.visibility_range_end = 620.0; mi.lod_bias = 0.6; veg.add_child(mi)
	save(veg, "vegetation"); save(col, "collision"); print("done in ", (Time.get_ticks_msec() - t0) / 1000.0, " s"); quit()
