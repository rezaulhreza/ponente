class_name Effects extends Node3D
# Tyre smoke, dust, thrown grit, sparks and skid marks. One pooled MultiMesh for puffs, one for specks, ribbons for marks.
const N := 230; const NS := 90; const RIB := 44; const RIBS := 90
var car: Car; var mm := MultiMesh.new(); var life := PackedFloat32Array(); var span := PackedFloat32Array(); var pos := PackedVector3Array(); var vel := PackedVector3Array(); var size := PackedFloat32Array(); var grow := PackedFloat32Array(); var rot := PackedFloat32Array(); var cols := PackedColorArray(); var head := 0; var acc := [0.0, 0.0, 0.0, 0.0]
var sm := MultiMesh.new(); var sl := PackedFloat32Array(); var sp := PackedVector3Array(); var sv := PackedVector3Array(); var sc := PackedColorArray(); var sh := 0
var rib: Array = []; var ribbons: Array[MeshInstance3D] = []; var skid_mat: ShaderMaterial; var rng := RandomNumberGenerator.new(); var amount := 1.0
func _ready() -> void:
	top_level = true; physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF; var q := QuadMesh.new(); q.size = Vector2.ONE; q.material = Mats.shader_mat("puff", {sheet = load("res://assets/tex/puff.png")}); mm.transform_format = MultiMesh.TRANSFORM_3D; mm.use_colors = true; mm.use_custom_data = true; mm.mesh = q; mm.instance_count = N; _add(mm)
	var b := BoxMesh.new(); b.size = Vector3.ONE; var bm := StandardMaterial3D.new(); bm.vertex_color_use_as_albedo = true; bm.emission_enabled = true; bm.emission = Color.BLACK; bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; b.material = bm; sm.transform_format = MultiMesh.TRANSFORM_3D; sm.use_colors = true; sm.mesh = b; sm.instance_count = NS; _add(sm)
	for a: PackedFloat32Array in [life, span, size, grow, rot]: a.resize(N)
	life.resize(N); span.resize(N); size.resize(N); grow.resize(N); rot.resize(N); pos.resize(N); vel.resize(N); cols.resize(N); sl.resize(NS); sp.resize(NS); sv.resize(NS); sc.resize(NS)
	for i in N: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)); mm.set_instance_color(i, Color.TRANSPARENT)
	for i in NS: sm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	skid_mat = Mats.shader_mat("skid", {noise_t = Mats.tex("noise"), light_map = load("res://world/light.png")}); skid_mat.render_priority = -1
	for i in 4: rib.append({p = PackedVector3Array(), c = PackedColorArray(), u = PackedVector2Array(), n = PackedVector3Array(), last = Vector3.INF, mi = null, d = 0.0})
	car.impact.connect(_hit)
func _add(m: MultiMesh) -> void: var i := MultiMeshInstance3D.new(); i.multimesh = m; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; i.custom_aabb = AABB(Vector3(-2000, -200, -2000), Vector3(4000, 900, 4000)); i.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF; add_child(i)
func puff(p: Vector3, v: Vector3, s: float, g: float, t: float, c: Color) -> void: head = (head + 1) % N; pos[head] = p; vel[head] = v; size[head] = s; grow[head] = g; life[head] = t; span[head] = t; rot[head] = rng.randf() * TAU; cols[head] = c; mm.set_instance_custom_data(head, Color(rot[head], rng.randf(), 0, 0))
func speck(p: Vector3, v: Vector3, t: float, c: Color) -> void: sh = (sh + 1) % NS; sp[sh] = p; sv[sh] = v; sl[sh] = t; sc[sh] = c
func clear() -> void:
	for i in N: life[i] = 0.0
	for r in ribbons: r.queue_free()
	ribbons.clear()
	for r in rib: r.last = Vector3.INF; r.p.clear(); r.c.clear(); r.u.clear(); r.n.clear(); r.mi = null
func _hit(s: float, at: Vector3, kind: String) -> void:
	if kind == "col_steel":
		for i in int(clampf(s * 9.0, 4.0, 26.0)): speck(at, Vector3(rng.randfn(0, 2.6), rng.randf_range(0.5, 4.0), rng.randfn(0, 2.6)) + car.linear_velocity * 0.55, rng.randf_range(0.25, 0.6), Color(3.2, 1.7, 0.5))
	elif kind == "col_stone" or kind == "solid" or kind == "terrain":
		for i in 4: puff(at, Vector3(rng.randfn(0, 1.2), rng.randf_range(0.3, 1.4), rng.randfn(0, 1.2)), 0.5, 1.6, rng.randf_range(0.6, 1.2), Color(0.55, 0.48, 0.38, 0.30))
func _physics_process(dt: float) -> void:
	if car.wheels.is_empty(): return
	var cv := car.linear_velocity
	for i in 4:
		var w := car.wheels[i]; var on_road := w.surf == "road"; var sl_ := w.scrub; var rate := 0.0; var c := Color.WHITE; var r: Dictionary = rib[i]
		if w.hit and on_road and sl_ > 2.6: rate = clampf((sl_ - 2.6) * 7.0, 0.0, 46.0); c = Color(0.86, 0.87, 0.90, clampf(sl_ * 0.034, 0.05, 0.40))
		elif w.hit and not on_road and w.surf != "solid" and absf(w.vx) + sl_ > 3.0: rate = clampf((absf(w.vx) * 0.5 + sl_ * 2.0), 0.0, 34.0); c = Color(0.66, 0.54, 0.39, clampf(0.10 + sl_ * 0.02 + absf(w.vx) * 0.006, 0.0, 0.36))
		acc[i] += rate * dt * amount
		while acc[i] > 1.0:
			acc[i] -= 1.0; var drift := cv * (0.30 if on_road else 0.45); puff(w.pos + Vector3(rng.randfn(0, 0.10), 0.10, rng.randfn(0, 0.10)), drift + Vector3(rng.randfn(0, 0.5), rng.randf_range(0.4, 1.1), rng.randfn(0, 0.5)), 0.42, 2.6 if on_road else 2.0, rng.randf_range(0.9, 1.9), c)
			if not on_road and rng.randf() < 0.45: speck(w.pos + Vector3(0, 0.05, 0), cv * 0.5 + Vector3(rng.randfn(0, 1.4), rng.randf_range(1.0, 3.4), rng.randfn(0, 1.4)), 0.7, Color(0.24, 0.18, 0.11))
		var mark := w.hit and w.surf != "solid" and (sl_ > 1.6 if on_road else absf(w.vx) > 2.0)
		if not mark: r.last = Vector3.INF; continue
		if r.last != Vector3.INF and r.last.distance_squared_to(w.pos) < 0.085: continue
		if r.last == Vector3.INF or r.mi == null or r.p.size() >= RIB * 2: _start(r, r.last != Vector3.INF)
		var lat: Vector3 = (car.global_transform.basis.x if w.pos.distance_to(r.last) > 50.0 or r.last == Vector3.INF else (w.pos - r.last).cross(w.normal)).normalized() * (0.125 if i < 2 else 0.150); r.d += 0.3; var col := Color(0.012, 0.012, 0.013, clampf((sl_ - 1.4) * 0.12, 0.05, 0.62)) if on_road else Color(0.10, 0.075, 0.048, 0.35)
		_point(r, w.pos + w.normal * 0.014, lat, w.normal, col); r.last = w.pos
		if r.p.size() >= 4: _mesh(r)
	var sc_t: int = car.hits.get("scrape", -100)
	if car.tick - sc_t < 2 and car.hits.get("scrape_kind", "") == "col_steel" and car.speed > 8.0 and rng.randf() < 0.6: speck(car.hits.scrape_at, cv * 0.7 + Vector3(rng.randfn(0, 1.2), rng.randf_range(0.2, 2.4), rng.randfn(0, 1.2)), 0.4, Color(3.2, 1.7, 0.5))
func _start(r: Dictionary, carry: bool) -> void:
	var tail := []
	if carry and r.p.size() >= 2: var k: int = r.p.size(); tail = [r.p[k - 2], r.p[k - 1], r.c[k - 1], r.n[k - 1]]
	r.p = PackedVector3Array(); r.c = PackedColorArray(); r.u = PackedVector2Array(); r.n = PackedVector3Array()
	if tail.size(): r.p.append(tail[0]); r.p.append(tail[1]); r.c.append(tail[2]); r.c.append(tail[2]); r.n.append(tail[3]); r.n.append(tail[3]); r.u.append(Vector2(0, r.d)); r.u.append(Vector2(1, r.d))
	var mi := MeshInstance3D.new(); mi.mesh = ArrayMesh.new(); mi.material_override = skid_mat; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; mi.physics_interpolation_mode = PHYSICS_INTERPOLATION_MODE_OFF; add_child(mi); ribbons.append(mi); r.mi = mi
	if ribbons.size() > RIBS: ribbons.pop_front().queue_free()
func _point(r: Dictionary, p: Vector3, lat: Vector3, n: Vector3, c: Color) -> void: r.p.append(p - lat); r.p.append(p + lat); r.c.append(c); r.c.append(c); r.n.append(n); r.n.append(n); r.u.append(Vector2(0, r.d)); r.u.append(Vector2(1, r.d))
func _mesh(r: Dictionary) -> void:
	if not is_instance_valid(r.mi): return
	var a := []; a.resize(Mesh.ARRAY_MAX); a[Mesh.ARRAY_VERTEX] = r.p; a[Mesh.ARRAY_NORMAL] = r.n; a[Mesh.ARRAY_COLOR] = r.c; a[Mesh.ARRAY_TEX_UV] = r.u; var m: ArrayMesh = r.mi.mesh; m.clear_surfaces(); m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLE_STRIP, a)
func _process(dt: float) -> void:
	var wind := Vector3(0.9, 0.12, -0.2)
	for i in N:
		if life[i] <= 0.0: continue
		life[i] -= dt
		if life[i] <= 0.0: mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)); continue
		vel[i] = vel[i].lerp(wind, 1.0 - exp(-dt * 1.9)); pos[i] += vel[i] * dt; size[i] += grow[i] * dt; var k := life[i] / span[i]; var c := cols[i]; c.a *= minf((1.0 - k) * 9.0, 1.0) * k * k; mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * size[i]), pos[i])); mm.set_instance_color(i, c)
	for i in NS:
		if sl[i] <= 0.0: continue
		sl[i] -= dt; sv[i].y -= 9.8 * dt; sp[i] += sv[i] * dt; var hot := sc[i].r > 1.0; var z := maxf(sv[i].length(), 0.1)
		if sl[i] <= 0.0: sm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO)); continue
		var f := sv[i] / z; var bs := Basis.looking_at(f, Vector3.UP if absf(f.y) < 0.95 else Vector3.RIGHT); sm.set_instance_transform(i, Transform3D(bs * Basis.from_scale(Vector3(0.007, 0.007, clampf(z * 0.018, 0.02, 0.35)) if hot else Vector3.ONE * 0.022), sp[i])); sm.set_instance_color(i, sc[i])
