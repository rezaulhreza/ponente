class_name Mats
# Builds every world material once. Names match the material slots in the Blender files.
const T := "res://assets/tex/"
static var cache := {}
static func tex(n: String) -> Texture2D: return load(T + n + ".png")
static func shader_mat(sh: String, p: Dictionary) -> ShaderMaterial:
	var m := ShaderMaterial.new(); m.shader = load("res://shaders/%s.gdshader" % sh)
	for k in p: m.set_shader_parameter(k, p[k])
	return m
static func surf(set_: String, tint := Color.WHITE, scale := 0.4, mesh_uv := false, tunnel := 0.0, nd := 1.0, grime := 0.35) -> ShaderMaterial:
	return shader_mat("surface", {alb = tex(set_ + "_d"), nrm = tex(set_ + "_n"), noise_t = tex("noise"), light_map = load("res://world/light.png"), tint = tint, scale = scale, mesh_uv = mesh_uv, tunnel = tunnel, nd = nd, grime = grime})
static func std(c: Color, rough := 0.6, metal := 0.0, emit := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new(); m.albedo_color = c; m.roughness = rough; m.metallic = metal
	if emit > 0.0: m.emission_enabled = true; m.emission = c; m.emission_energy_multiplier = emit
	return m
static func terrain(far := false, holes := false) -> ShaderMaterial:
	return shader_mat("terrain_holes" if holes else "terrain", {far = far, splat = load("res://world/splat.png"), tnormal = load("res://world/tnormal.png"), light_map = load("res://world/light.png"), noise_t = tex("noise"), grass_d = tex("withered_grass_d"), grass_n = tex("withered_grass_n"), turf_d = tex("sparse_grass_d"), forest_d = tex("forest_ground_04_d"), forest_n = tex("forest_ground_04_n"), rock_d = tex("rock_face_03_d"), rock_n = tex("rock_face_03_n"), rock2_d = tex("marble_cliff_03_d"), sand_d = tex("coast_sand_01_d"), gravel_d = tex("sandy_gravel_02_d"), gravel_n = tex("sandy_gravel_02_n")})
static func road(length: float) -> ShaderMaterial:
	return shader_mat("road", {track_len = length, light_map = load("res://world/light.png"), noise_t = tex("noise"), fine_d = tex("asphalt_track_d"), fine_n = tex("asphalt_track_n"), worn_d = tex("asphalt_02_d"), worn_n = tex("asphalt_02_n"), gravel_d = tex("sandy_gravel_02_d"), gravel_n = tex("sandy_gravel_02_n")})
static func by_name(n: String, tunnel := false) -> Material:
	var key := n + ("_t" if tunnel else "")
	if cache.has(key): return cache[key]
	var m: Material
	match n:
		"stone_wall": m = surf("yellow_stone_wall", Color(0.80, 0.74, 0.64), 0.42, false, 0.0, 1.2)
		"stone_cope": m = surf("concrete_layers_02", Color(1.12, 0.98, 0.78), 0.5, false, 0.0, 0.8, 0.5)
		"concrete": m = surf("concrete_layers_02", Color(0.96, 0.90, 0.80), 0.28, false, 1.0 if tunnel else 0.0, 0.8, 0.55)
		"stucco_white": m = surf("white_stucco", Color(0.86, 0.80, 0.70), 0.5)
		"stucco_ochre": m = surf("white_stucco", Color(0.76, 0.54, 0.31), 0.5)
		"stucco_rose": m = surf("white_stucco", Color(0.74, 0.47, 0.36), 0.5)
		"stucco_cream": m = surf("white_stucco", Color(0.85, 0.73, 0.53), 0.5)
		"roof_tiles": m = surf("clay_roof_tiles_02", Color(1.0, 0.92, 0.86), 0.42)
		"wood": m = std(Color(0.13, 0.075, 0.04), 0.8)
		"shutter_green": m = std(Color(0.07, 0.14, 0.095), 0.65)
		"shutter_blue": m = std(Color(0.08, 0.16, 0.22), 0.65)
		"shutter_brown": m = std(Color(0.15, 0.08, 0.045), 0.65)
		"window_glass": m = std(Color(0.02, 0.025, 0.03), 0.06); m.metallic_specular = 0.9
		"window_lit": m = std(Color(1.0, 0.56, 0.22), 0.5, 0.0, 1.6)
		"lamp": m = std(Color(1.0, 0.66, 0.32), 0.5, 0.0, 9.0)
		"steel": m = std(Color(0.52, 0.53, 0.54), 0.46, 0.85)
		"steel_dark": m = std(Color(0.26, 0.26, 0.26), 0.6, 0.7)
		"dark_metal": m = std(Color(0.028, 0.028, 0.03), 0.42, 0.5)
		"white_paint": m = std(Color(0.74, 0.72, 0.68), 0.55)
		"black_paint": m = std(Color(0.02, 0.02, 0.02), 0.5)
		"reflector": m = std(Color(1.0, 0.30, 0.04), 0.25, 0.0, 0.7)
		"chevron_red": m = std(Color(0.50, 0.022, 0.015), 0.45)
		_: m = std(Color(1, 0, 1)); push_warning("no material for " + n)
	cache[key] = m; return m
