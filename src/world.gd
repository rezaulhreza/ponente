class_name World extends Node3D
# Loads the baked circuit, sets sky, sun, fog and ocean, and answers track queries.
var info: Dictionary; var road: PackedFloat32Array; var n := 0; var cols := 0; var ds := 2.0; var length := 0.0; var half_width := 4.6
var sun: DirectionalLight3D; var env: Environment; var sky_mat: ShaderMaterial
func _ready() -> void:
	info = JSON.parse_string(FileAccess.get_file_as_string("res://world/world.json")); road = FileAccess.get_file_as_bytes("res://world/road.bin").to_float32_array(); n = int(info.n); cols = int(info.cols); ds = info.ds; length = info.length; half_width = info.width
	for s in ["terrain", "road", "props", "vegetation", "collision"]: add_child(load("res://world/scene/%s.scn" % s).instantiate())
	var sd := Vector3(info.sun[0], info.sun[1], info.sun[2]).normalized(); RenderingServer.global_shader_parameter_set("sun_dir", sd)
	sun = DirectionalLight3D.new(); sun.look_at_from_position(Vector3.ZERO, -sd); sun.light_color = Color(1.0, 0.78, 0.55); sun.light_energy = 4.2; sun.light_angular_distance = 0.6; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 230.0; sun.directional_shadow_split_1 = 0.055; sun.directional_shadow_split_2 = 0.16; sun.directional_shadow_split_3 = 0.42; sun.directional_shadow_blend_splits = true; sun.directional_shadow_fade_start = 0.8; sun.shadow_bias = 0.04; sun.shadow_normal_bias = 1.4; sun.shadow_blur = 1.1; sun.light_volumetric_fog_energy = 1.0; add_child(sun)
	env = Environment.new(); var sky := Sky.new(); sky_mat = Mats.shader_mat("sky", {pano = load("res://assets/sky/sky_a.hdr"), sun = sd, pano_sun = Vector2(38.5, 7.9), energy = 1.0}); sky.sky_material = sky_mat; sky.radiance_size = Sky.RADIANCE_SIZE_256; sky.process_mode = Sky.PROCESS_MODE_QUALITY
	env.background_mode = Environment.BG_SKY; env.sky = sky; env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY; env.ambient_light_energy = 1.0; env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_AGX; env.tonemap_exposure = 1.0; env.tonemap_white = 8.0
	env.ssao_enabled = true; env.ssao_radius = 1.4; env.ssao_intensity = 1.6; env.ssao_power = 1.4
	env.glow_enabled = true; env.glow_intensity = 0.55; env.glow_bloom = 0.02; env.glow_hdr_threshold = 1.3; env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true; env.fog_mode = Environment.FOG_MODE_EXPONENTIAL; env.fog_light_color = Color(0.80, 0.70, 0.64); env.fog_light_energy = 0.75; env.fog_density = 0.00034; env.fog_sun_scatter = 0.22; env.fog_aerial_perspective = 0.55; env.fog_sky_affect = 0.12; env.fog_height = 6.0; env.fog_height_density = 0.004
	env.adjustment_enabled = true; env.adjustment_contrast = 1.08; env.adjustment_saturation = 1.12
	_sign()
	var we := WorldEnvironment.new(); we.environment = env; add_child(we)
	var sea := MeshInstance3D.new(); var pm := PlaneMesh.new(); pm.size = Vector2(26000, 26000); pm.subdivide_width = 16; pm.subdivide_depth = 16; sea.mesh = pm; sea.material_override = Mats.shader_mat("ocean", {waves = Mats.tex("ocean_n"), sea = load("res://world/sea.png"), noise_t = Mats.tex("noise")}); sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(sea)
func at(s: float) -> Dictionary:
	var q := fposmod(s, length) / ds; var i := int(q) % n; var j := (i + 1) % n; var f := q - floorf(q); var a := i * cols; var b := j * cols
	var p := Vector3(road[a], road[a + 1], road[a + 2]).lerp(Vector3(road[b], road[b + 1], road[b + 2]), f); var t := Vector3(road[a + 3], 0, road[a + 4]).lerp(Vector3(road[b + 3], 0, road[b + 4]), f).normalized(); t.y = (road[b + 1] - road[a + 1]) / ds; t = t.normalized()
	return {pos = p, dir = t, right = Vector3(-t.z, 0, t.x).normalized(), k = lerpf(road[a + 5], road[b + 5], f), bank = lerpf(road[a + 6], road[b + 6], f), tunnel = road[a + 9] > 0.5, bridge = road[a + 10] > 0.5}
func nearest(p: Vector3, hint := -1) -> int:
	var best := 1e18; var bi := 0
	if hint >= 0:
		for o in range(-12, 13):
			var i := posmod(hint + o, n); var d := Vector3(road[i * cols] - p.x, (road[i * cols + 1] - p.y) * 0.5, road[i * cols + 2] - p.z).length_squared()
			if d < best: best = d; bi = i
		if best < 900.0: return bi
	best = 1e18
	for i in n:
		var d := Vector3(road[i * cols] - p.x, (road[i * cols + 1] - p.y) * 0.5, road[i * cols + 2] - p.z).length_squared()
		if d < best: best = d; bi = i
	return bi
func locate(p: Vector3, hint := -1) -> Dictionary:
	var i := nearest(p, hint); var a := i * cols; var d := p - Vector3(road[a], road[a + 1], road[a + 2]); var tx := road[a + 3]; var tz := road[a + 4]
	return {i = i, s = fposmod(i * ds + d.x * tx + d.z * tz, length), lat = -d.x * tz + d.z * tx, dy = d.y, tunnel = road[a + 9] > 0.5}
func _sign() -> void:      # name on both faces of the start gantry
	var a := at(0.0); var up := Vector3.UP; var m := StandardMaterial3D.new(); m.albedo_color = Color(0.86, 0.86, 0.83); m.roughness = 0.6
	for side in [1.0, -1.0]:
		var t := TextMesh.new(); t.text = "PONENTE"; t.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf"); t.font_size = 64; t.pixel_size = 0.0118; t.depth = 0.03; t.material = m
		var i := MeshInstance3D.new(); i.mesh = t; i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF; add_child(i)
		var d: Vector3 = Vector3(a.dir.x, 0, a.dir.z).normalized() * side; i.global_transform = Transform3D(Basis(d.cross(up), up, -d), a.pos + up * 5.95 - d * 0.18)
