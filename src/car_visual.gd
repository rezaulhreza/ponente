class_name CarVisual extends Node3D
# The visible car: materials, wheels, steering wheel, lamps, live instrument panel and the light that reaches it.
const PAINTS := [["Rosso", Color(0.52, 0.010, 0.008), Color(0.20, 0.0, 0.004)], ["Ponente blue", Color(0.012, 0.060, 0.155), Color(0.0, 0.012, 0.05)], ["Argento", Color(0.46, 0.47, 0.47), Color(0.16, 0.17, 0.18)], ["Verde", Color(0.012, 0.075, 0.040), Color(0.0, 0.02, 0.012)]]
var car: Car; var model: Node3D; var wheels: Array[Node3D] = []; var cals: Array[Node3D] = []; var spins := [0.0, 0.0, 0.0, 0.0]; var defl := [0.0, 0.0, 0.0, 0.0]; var sw: Node3D; var sw_basis: Basis; var axis := Vector3.BACK
var mats := {}; var light_img: Image; var lamp: Array[SpotLight3D] = []; var cl := Vector4(1, 1, 0, 0.5); var gauge: Gauge; var gauge_vp: SubViewport; var sw_angle := 0.0; var brake_glow := 0.0; var dirt := 0.35; var paint: ShaderMaterial; var contact: MeshInstance3D; var brake_mat: ShaderMaterial; var wheel_turns := 900.0

static func m(p: Dictionary) -> ShaderMaterial:
	var q := {ao_t = load("res://assets/car/ao.png"), flake_t = load("res://assets/car/flake_n.png"), noise_t = Mats.tex("noise")}; q.merge(p); return Mats.shader_mat("car", q)
func _f458() -> void:
	var v := func(p: Dictionary) -> ShaderMaterial: p.vertex_ao = 1.0; return m(p)
	mats = {
		"Paint": v.call({col = PAINTS[0][1], edge_col = PAINTS[0][2], edge = 0.5, metal = 0.25, rough = 0.34, coat = 1.0, flake = 0.22, dirt = 0.6}),
		"Black": v.call({col = Color(0.008, 0.0085, 0.0095), rough = 0.50, spec = 0.25, dirt = 0.12}), "Dark": v.call({col = Color(0.010, 0.0105, 0.012), rough = 0.58, spec = 0.22, dirt = 0.12}), "Grey": v.call({col = Color(0.045, 0.046, 0.048), rough = 0.5, spec = 0.45}),
		"Metal": v.call({col = Color(0.46, 0.46, 0.47), metal = 1.0, rough = 0.36}), "Chrome": v.call({col = Color(0.80, 0.81, 0.82), metal = 1.0, rough = 0.10}), "Grille": v.call({col = Color(0.012, 0.012, 0.012), rough = 0.7}), "Rubber": v.call({col = Color(0.008, 0.008, 0.009), rough = 0.8, spec = 0.15}),
		"Badge": v.call({col = Color(0.72, 0.50, 0.02), rough = 0.35, coat = 0.8}), "Leather": v.call({col = Color(0.030, 0.028, 0.027), rough = 0.64, spec = 0.42, inside = 1.0}), "Stitch": v.call({col = Color(0.34, 0.012, 0.012), rough = 0.6, inside = 1.0}), "Carpet": v.call({col = Color(0.018, 0.018, 0.019), rough = 1.0, spec = 0.1, inside = 1.0}),
		"Carbon": v.call({col = Color(0.020, 0.020, 0.022), rough = 0.32, coat = 0.9, inside = 1.0}), "Blue": v.call({col = Color(0.02, 0.12, 0.5), rough = 0.4}), "Plastic": v.call({col = Color(0.022, 0.022, 0.023), rough = 0.6, inside = 1.0}), "Button": v.call({col = Color(0.55, 0.012, 0.010), rough = 0.35, coat = 0.6, inside = 1.0}),
		"Rim": v.call({col = Color(0.30, 0.30, 0.31), metal = 0.95, rough = 0.28, coat = 0.4, dirt = 0.3}), "RimFace": v.call({col = Color(0.50, 0.50, 0.51), metal = 1.0, rough = 0.22, coat = 0.4, dirt = 0.3}), "Nuts": v.call({col = Color(0.12, 0.12, 0.12), metal = 0.8, rough = 0.4}), "Disc": v.call({col = Color(0.30, 0.30, 0.31), metal = 0.8, rough = 0.42}), "Tyre": v.call({col = Color(0.0065, 0.0070, 0.0080), rough = 0.80, spec = 0.12, dirt = 0.02}),
		"Brakelight": v.call({col = Color(0.26, 0.006, 0.004), rough = 0.16, coat = 1.0, glow = Color(1.0, 0.012, 0.004), glow_e = 0.6}), "Tail": v.call({col = Color(0.26, 0.006, 0.004), rough = 0.16, coat = 1.0, glow = Color(1.0, 0.012, 0.004), glow_e = 0.15}),
		"Led": v.call({col = Color(0.8, 0.8, 0.8), rough = 0.2, glow = Color(0.92, 0.96, 1.0), glow_e = 5.0}), "Projector": v.call({col = Color(0.7, 0.72, 0.75), metal = 0.6, rough = 0.08, coat = 1.0, glow = Color(1.0, 0.95, 0.86), glow_e = 1.2}), "Glass": Mats.shader_mat("glass", {alpha = 0.45})}
	paint = mats["Paint"]
func _concept() -> void:
	var t := "res://assets/car/"
	mats = {
		"Paint 1 Carmine": m({col = PAINTS[0][1], edge_col = PAINTS[0][2], edge = 0.55, metal = 0.55, rough = 0.36, coat = 1.0, flake = 0.5, dirt = 0.7}),
		"Paint 2 Carmine": m({col = Color(0.018, 0.019, 0.021), metal = 0.35, rough = 0.42, coat = 0.55, dirt = 1.0}),
		"Material_2": m({col = Color(0.016, 0.016, 0.017), rough = 0.62, spec = 0.4, dirt = 0.6}),
		"Mechanical": m({col = Color(0.10, 0.10, 0.11), metal = 0.75, rough = 0.5, nmap = load(t + "mech_n.png"), nd = 1.0, dirt = 0.8}),
		"Interior 1": m({col = Color(0.020, 0.020, 0.022), rough = 0.72, spec = 0.35, nmap = load(t + "weave_n.png"), nd = 0.5, inside = 1.0}),
		"Interior 2": m({col = Color(0.045, 0.043, 0.042), rough = 0.95, spec = 0.2, nmap = load(t + "stitch_n.png"), nd = 0.8, inside = 1.0}),
		"Interior 3 Carmine": m({col = Color(0.27, 0.105, 0.040), rough = 0.58, spec = 0.4, nmap = load(t + "weave_n.png"), nd = 0.6, inside = 1.0}),
		"Panel Sides": m({col = Color(0.022, 0.022, 0.024), rough = 0.45, coat = 0.3, nmap = load(t + "weave_n.png"), nd = 0.4, inside = 1.0}),
		"Floormat": m({col = Color(0.012, 0.012, 0.012), rough = 0.98, spec = 0.1, inside = 1.0}), "Hardware": m({col = Color(0.56, 0.56, 0.57), metal = 1.0, rough = 0.32, inside = 1.0}),
		"Mirror": m({col = Color(0.86, 0.87, 0.88), metal = 1.0, rough = 0.03, ao_amount = 0.0}), "Brake": m({col = Color(0.62, 0.36, 0.03), rough = 0.4, coat = 0.6, ao_amount = 0.6}),
		"Disc": m({col = Color(0.42, 0.42, 0.43), metal = 1.0, rough = 0.34, nmap = load(t + "disc_n.png"), nd = 1.0, nscale = Vector2(6, 6), ao_amount = 0.5}),
		"Rim1": m({col = Color(0.10, 0.10, 0.105), metal = 0.95, rough = 0.30, coat = 0.4, dirt = 0.35}), "Rim2": m({col = Color(0.44, 0.44, 0.45), metal = 1.0, rough = 0.24, coat = 0.3, dirt = 0.35}),
		"Tireside": m({col = Color(0.016, 0.016, 0.017), rough = 0.82, spec = 0.35, nmap = load(t + "side_n.png"), nd = 1.0, ao_amount = 0.5}), "Tiretread": m({col = Color(0.022, 0.021, 0.021), rough = 0.92, spec = 0.3, nmap = load(t + "tread_n.png"), nd = 1.0, ao_amount = 0.5}),
		"Headlight": m({col = Color(0.8, 0.8, 0.8), rough = 0.15, glow = Color(1.0, 0.93, 0.82), glow_e = 3.0, ao_amount = 0.0}), "Brakelight": m({col = Color(0.25, 0.006, 0.004), rough = 0.2, coat = 1.0, glow = Color(1.0, 0.03, 0.012), glow_e = 0.8, ao_amount = 0.0}),
		"Signallight": m({col = Color(0.35, 0.12, 0.01), rough = 0.25, coat = 1.0, ao_amount = 0.0}), "Glass": Mats.shader_mat("glass", {})}
	paint = mats["Paint 1 Carmine"]
	var pm := StandardMaterial3D.new(); pm.albedo_texture = load(t + "plate.png"); pm.roughness = 0.45; mats["Plate"] = pm
func _ready() -> void:
	if Car.spec.kind == "f458": _f458()
	else: _concept()
	brake_mat = mats["Brakelight"]; var gs := Vector2i(1024, 512) if Car.spec.kind == "f458" else Vector2i(1024, 256); gauge_vp = SubViewport.new(); gauge_vp.size = gs; gauge_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS; gauge_vp.disable_3d = true; gauge_vp.transparent_bg = true; gauge = Gauge.new(); gauge.car = car; gauge.size = gs; gauge_vp.add_child(gauge); add_child(gauge_vp)
	var dm := StandardMaterial3D.new(); dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; dm.albedo_texture = gauge_vp.get_texture(); dm.albedo_color = Color(1.25, 1.25, 1.25); mats["Dashboard"] = dm
	model = load(Car.spec.model).instantiate(); add_child(model)
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mi.mesh.get_surface_count():
			var n: String = mi.mesh.surface_get_material(i).resource_name if mi.mesh.surface_get_material(i) else ""
			if mats.has(n): mi.set_surface_override_material(i, mats[n])
			else: push_warning("car material missing: " + n)
		if mi.name in ["Glass", "Dash", "Interior", "Lamps", "SteeringWheel", "Column"]: mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if Car.spec.kind == "f458":
		for q in [[Vector3(-0.349, 0.840, -0.667), Vector2(0.116, 0.116), Vector3(0.5, 1.0, 1), Vector3(0, 0, 0)], [Vector3(-0.474, 0.798, -0.660), Vector2(0.088, 0.058), Vector3(0.5, 0.5, 1), Vector3(0.5, 0, 0)], [Vector3(-0.222, 0.798, -0.660), Vector2(0.088, 0.058), Vector3(0.5, 0.5, 1), Vector3(0.5, 0.5, 0)]]:
			var qm := QuadMesh.new(); qm.size = q[1]; var mi := MeshInstance3D.new(); mi.mesh = qm; mi.position = q[0]; mi.rotation_degrees.x = -10.0; var gm: StandardMaterial3D = dm.duplicate(); gm.uv1_scale = q[2]; gm.uv1_offset = q[3]; gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR; gm.alpha_scissor_threshold = 0.5; mi.material_override = gm; mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(mi)
	for tag in ["FL", "FR", "RL", "RR"]:
		for l in [["Wheel_", wheels], ["Caliper_" if Car.spec.kind == "concept" else "Brake_", cals]]: var nd: Node3D = model.find_child(l[0] + tag, true, false); nd.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; l[1].append(nd)
	sw = model.find_child("SteeringWheel", true, false); sw_basis = sw.basis; axis = (Car.spec.steer_axis as Vector3).normalized(); sw.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	light_img = (load("res://world/light.png") as Texture2D).get_image()
	if light_img.is_compressed(): light_img.decompress()
	for x in [-0.66, 0.66]:
		var s := SpotLight3D.new(); s.position = Vector3(x, 0.62, -2.30); s.rotation_degrees = Vector3(-3.0, 0, 0); s.spot_range = 48.0; s.spot_angle = 27.0; s.spot_angle_attenuation = 1.4; s.light_color = Color(1.0, 0.93, 0.82); s.light_energy = 0.0; s.visible = false; s.distance_fade_enabled = false; add_child(s); lamp.append(s)
	var pl := PlaneMesh.new(); pl.size = Vector2(2.9, 5.3); pl.subdivide_depth = 6; contact = MeshInstance3D.new(); contact.mesh = pl; contact.material_override = Mats.shader_mat("contact", {}); contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; contact.position.z = (Car.FZ + Car.RZ) * 0.5 - 0.05; add_child(contact)
func set_paint(i: int) -> void: paint.set_shader_parameter("col", PAINTS[i][1]); paint.set_shader_parameter("edge_col", PAINTS[i][2])
func light_at(p: Vector3) -> Vector2:
	var s := light_img.get_width(); var c := light_img.get_pixel(clampi(int((p.x + 1024.0) / 2048.0 * s), 0, s - 1), clampi(int((p.z + 1024.0) / 2048.0 * s), 0, s - 1)); return Vector2(c.r, c.g)
func _process(dt: float) -> void:
	if car == null or car.wheels.is_empty(): return
	for i in 4:
		var w := car.wheels[i]; spins[i] = fposmod(spins[i] + w.omega * dt, TAU); defl[i] = lerpf(defl[i], clampf(w.defl, -0.10, 0.075), 1.0 - exp(-dt * 40.0)); var h: Vector3 = Car.HUB[i] + Vector3(0, defl[i], 0); var st := Basis(Vector3.UP, -w.steer); var camber := Basis(Vector3.BACK, (0.018 if i % 2 == 0 else -0.018) * -1.0)
		wheels[i].transform = Transform3D(st * camber * Basis(Vector3.RIGHT, -spins[i]), h); cals[i].transform = Transform3D(st * camber, h)
	var w4 := car.wheels; contact.visible = w4[0].hit and w4[1].hit and w4[2].hit and w4[3].hit
	if contact.visible:      # lie on the plane through the four tyre contacts, in car space
		var yf: float = Car.HUB[0].y + (defl[0] + defl[1]) * 0.5; var yr: float = Car.HUB[2].y + (defl[2] + defl[3]) * 0.5; contact.rotation = Vector3(atan2(yf - yr, Car.WB), 0, atan2((defl[1] - defl[0] + defl[3] - defl[2]) * 0.5, 1.65)); contact.position.y = (yf + yr) * 0.5 - Car.RADIUS + 0.012
	var want := car.steer / Car.MAX_STEER * deg_to_rad(wheel_turns * 0.5) if car.wheel_steer else car.steer / Car.MAX_STEER * deg_to_rad(330.0)
	sw_angle = lerpf(sw_angle, want, 1.0 - exp(-dt * 30.0)); sw.basis = Basis(axis, -sw_angle) * sw_basis
	var p := global_position; var l := light_at(p); var tun: bool = car.where.get("tunnel", false); var tgt := Vector4(l.x, l.y, 0.0, dirt)
	if tun: var z := absf(fposmod(car.where.s / 10.0 + 0.5, 1.0) - 0.5) * 10.0; tgt = Vector4(0.0, 0.25, 0.9 * (0.8 / (1.0 + z * z * 0.16) + 0.2), dirt)
	cl = cl.lerp(tgt, 1.0 - exp(-dt * 10.0)); RenderingServer.global_shader_parameter_set("car_light", Vector4(cl.x, cl.y, cl.z if cl.z > 0.01 else 0.0, cl.w))
	var on := 1.0 if (car.brake > 0.04 and car.gear >= 0) or car.frozen else 0.0; brake_glow = lerpf(brake_glow, on, 1.0 - exp(-dt * 40.0)); brake_mat.set_shader_parameter("glow_e", 0.30 + brake_glow * 1.7)
	var hl := 1.0 if tun or l.y < 0.35 else 0.0
	for s in lamp: s.light_energy = move_toward(s.light_energy, hl * 9.0, dt * 30.0); s.visible = s.light_energy > 0.01

class Gauge extends Control:
	var car: Car; var f: Font; var t := 0.0
	func _ready() -> void: f = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf") if ResourceLoader.exists("res://assets/fonts/BarlowCondensed-SemiBold.ttf") else ThemeDB.fallback_font
	func _process(dt: float) -> void:
		t += dt
		if t > 0.033: t = 0.0; queue_redraw()
	func _txt(p: Vector2, s: String, sz: int, c: Color) -> void: var w := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x; draw_string(f, p + Vector2(-w * 0.5, sz * 0.36), s, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, c)
	func _draw() -> void:
		if Car.spec.kind == "f458": _dials(); return
		draw_rect(Rect2(0, 0, 1024, 256), Color(0.004, 0.005, 0.007)); var k := clampf(car.rpm / 9000.0, 0.0, 1.0); var ink := Color(0.93, 0.94, 0.92)
		for i in 60:
			var q := i / 60.0; var x := 120.0 + q * 784.0; var red := q > 8000.0 / 9000.0; var lit := q < k; draw_rect(Rect2(x, 40.0 + 26.0 * (1.0 - sin(q * PI)), 9.0, 40.0), (Color(1.0, 0.10, 0.05) if red else ink) if lit else Color(0.10, 0.11, 0.12))
		var g := "R" if car.gear < 0 else "N" if car.gear == 0 else str(car.gear); draw_string(f, Vector2(462, 226), g, HORIZONTAL_ALIGNMENT_CENTER, 100, 140, Color(1.0, 0.36, 0.10) if car.rpm > 7700.0 else ink)
		draw_string(f, Vector2(620, 206), str(int(absf(car.fwd_speed) * 3.6)), HORIZONTAL_ALIGNMENT_RIGHT, 200, 104, ink); draw_string(f, Vector2(832, 206), "km/h", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color(0.55, 0.57, 0.58)); draw_string(f, Vector2(190, 206), "%d" % (int(car.rpm / 50.0) * 50), HORIZONTAL_ALIGNMENT_LEFT, 240, 64, Color(0.70, 0.72, 0.72)); draw_string(f, Vector2(320, 206), "rpm", HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(0.45, 0.47, 0.48))
	func _dials() -> void:
		var c := Vector2(256, 256); var ink := Color(0.03, 0.03, 0.03); draw_circle(c, 252, Color(0.02, 0.02, 0.02)); draw_circle(c, 244, Color(0.93, 0.66, 0.03)); var a0 := deg_to_rad(135.0); var sweep := deg_to_rad(270.0)
		draw_arc(c, 226, a0 + sweep * 0.9, a0 + sweep, 24, Color(0.80, 0.03, 0.02), 22.0, true)
		for i in 51: var a := a0 + sweep * i / 50.0; var d := Vector2.from_angle(a); var big := i % 5 == 0; draw_line(c + d * (194.0 if big else 212.0), c + d * 236.0, ink, 7.0 if big else 3.0, true)
		for i in 11: _txt(c + Vector2.from_angle(a0 + sweep * i / 10.0) * 160.0, str(i), 58, ink)
		_txt(c + Vector2(0, 92), "R" if car.gear < 0 else "N" if car.gear == 0 else str(car.gear), 96, ink)
		var d := Vector2.from_angle(a0 + sweep * clampf(car.rpm / 10000.0, 0.0, 1.0)); var n := d.orthogonal(); draw_colored_polygon(PackedVector2Array([c - d * 46.0 + n * 9.0, c + d * 206.0 + n * 2.5, c + d * 206.0 - n * 2.5, c - d * 46.0 - n * 9.0]), Color(0.78, 0.02, 0.02)); draw_circle(c, 26, Color(0.03, 0.03, 0.03))
		var w := Color(0.92, 0.94, 0.95); var g := Color(0.50, 0.54, 0.56)
		for y in [0, 256]: draw_rect(Rect2(512, y, 512, 256), Color(0.008, 0.010, 0.013))
		_txt(Vector2(768, 372), str(int(absf(car.fwd_speed) * 3.6)), 150, w); _txt(Vector2(768, 474), "km/h", 40, g)
		_txt(Vector2(768, 34), "LAT %.2f g" % absf(car.g_force.x), 42, g); var o := Vector2(768, 148)
		for r in [40.0, 80.0]: draw_arc(o, r, 0, TAU, 40, Color(0.20, 0.23, 0.25), 3.0, true)
		draw_line(o - Vector2(92, 0), o + Vector2(92, 0), Color(0.20, 0.23, 0.25), 2.0); draw_line(o - Vector2(0, 92), o + Vector2(0, 92), Color(0.20, 0.23, 0.25), 2.0); draw_circle(o + Vector2(clampf(-car.g_force.x, -1.5, 1.5), clampf(car.g_force.z, -1.5, 1.5)).limit_length(1.4) * -60.0, 11, Color(0.93, 0.20, 0.06))
