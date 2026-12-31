class_name Quality
# Three presets. Each has a budget for shaded pixels and one for the finished picture; MetalFX fills the gap between them.
const NAMES := ["Performance", "Balanced", "Beauty"]; const SHADED := [0.72e6, 0.98e6, 2.6e6]; const FINISHED := [1.5e6, 2.05e6, 5.4e6]; const FLOOR := 0.42
static var slow := 0.0; static var frames := 0; static var clock := 0.0
static func apply(v: SubViewport, w: World, q: int) -> void:
	var s := Vector2(DisplayServer.window_get_size()); var px := maxf(s.x * s.y, 1.0); var o := minf(sqrt(FINISHED[q] / px), 1.0); v.size = Vector2i((s * o).round()); _scale(v, clampf(sqrt(SHADED[q] / (px * o * o)), 0.5, 1.0))
	v.mesh_lod_threshold = [2.5, 1.6, 0.8][q]; RenderingServer.directional_shadow_atlas_set_size([2048, 3072, 4096][q], true); w.sun.directional_shadow_max_distance = [120.0, 170.0, 260.0][q]; w.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q == 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; w.sun.directional_shadow_split_1 = 0.055 if q == 2 else 0.16; w.env.ssao_enabled = q == 2; clock = 0.0; frames = 0
static func _scale(v: SubViewport, k: float) -> void:
	var fx := k < 0.99 and RenderingServer.get_current_rendering_driver_name() == "metal"; v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if fx else Viewport.SCALING_3D_MODE_BILINEAR; v.use_taa = not fx; v.scaling_3d_scale = k
# A fanless Mac slows down when it is hot. If the game cannot hold 60 for three seconds, shade slightly fewer pixels.
static func guard(v: SubViewport, dt: float) -> void:
	clock += dt; frames += 1
	if clock < 3.0: return
	if frames / clock < 56.0 and v.scaling_3d_scale > FLOOR + 0.01 and DisplayServer.window_is_focused(): _scale(v, maxf(v.scaling_3d_scale * 0.92, FLOOR))
	clock = 0.0; frames = 0
