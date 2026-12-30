class_name Quality
# Three presets. The render scale is chosen from the window size so the M2 always shades a sensible number of pixels.
const NAMES := ["Performance", "Balanced", "Beauty"]; const PIXELS := [1.35e6, 2.1e6, 3.7e6]
static func apply(v: Viewport, w: World, q: int) -> void:
	var s := Vector2(DisplayServer.window_get_size()); var k := clampf(sqrt(PIXELS[q] / maxf(s.x * s.y, 1.0)), 0.5, 1.0); v.scaling_3d_scale = k; v.use_taa = false; v.msaa_3d = Viewport.MSAA_2X if q == 2 and k > 0.99 else Viewport.MSAA_DISABLED
	v.scaling_3d_mode = Viewport.SCALING_3D_MODE_METALFX_TEMPORAL if RenderingServer.get_current_rendering_driver_name() == "metal" and k < 0.99 else Viewport.SCALING_3D_MODE_BILINEAR
	if k >= 0.99: v.use_taa = true
	v.mesh_lod_threshold = [2.0, 1.2, 0.8][q]; RenderingServer.directional_shadow_atlas_set_size([2048, 4096, 4096][q], true); w.sun.directional_shadow_max_distance = [150.0, 200.0, 260.0][q]; w.sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if q > 0 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS; w.env.ssao_enabled = q > 0; w.env.glow_enabled = true
