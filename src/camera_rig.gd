class_name CameraRig extends Camera3D
# Chase, bonnet and cockpit views with weight, look-around and speed. Also the slow orbit behind the menu.
enum { CHASE, BONNET, COCKPIT, ORBIT }
const NAMES := ["Chase", "Bonnet", "Cockpit"]
var car: Car; var mode := CHASE; var look := Vector2.ZERO; var look_s := Vector2.ZERO; var yaw := 0.0; var dist := 5.4; var head := Vector3.ZERO; var hv := Vector3.ZERO; var shake := 0.0; var t := 0.0; var fov_scale := 1.0; var lean := 0.0; var orbit := 0.0; var orbit_spec := {}; var snap := true; var pitch_s := 0.0; var up_s := Vector3.UP; var reduce_motion := false
func _ready() -> void: near = 0.06; far = 14000.0; top_level = true; physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF; process_priority = 100
func cycle() -> void: mode = (mode + 1) % 3; snap = true
func bump(v: float) -> void: shake = minf(shake + v, 1.2)
func _process(dt: float) -> void:
	if car == null: return
	t += dt; dt = minf(dt, 0.05); var x := car.get_global_transform_interpolated(); var b := x.basis.orthonormalized(); var v := car.linear_velocity; var sp := v.length(); var k := clampf(sp / 62.0, 0.0, 1.0); look_s = look_s.lerp(look, 1.0 - exp(-dt * 9.0)); shake = maxf(shake - dt * 2.6, 0.0)
	var g := car.g_force * (0.35 if reduce_motion else 1.0); hv += ((-Vector3(clampf(g.x, -1.6, 1.6), clampf(g.y, -1.0, 1.0) * 0.5, clampf(g.z, -1.6, 1.6)) * 0.028 - head) * 130.0 - hv * 16.0) * dt; head += hv * dt
	var rough := car.road_buzz * 0.004 * (0.3 if reduce_motion else 1.0) * clampf(sp * 0.1, 0.0, 1.0) + shake * 0.035; var n := Vector3(sin(t * 61.0) + sin(t * 37.3), sin(t * 53.0 + 1.0) + sin(t * 71.7), 0) * rough
	match mode:
		CHASE:
			var hd := atan2(-b.z.x, -b.z.z); var want := hd
			if sp > 3.0 and car.fwd_speed > 0.0: want = lerp_angle(hd, atan2(v.x, v.z), 0.45)
			yaw = want if snap else lerp_angle(yaw, want, 1.0 - exp(-dt * lerpf(5.5, 9.0, k))); dist = lerpf(dist, 5.0 + 0.55 * k + clampf(-g.z, -1.0, 1.0) * 0.35, 1.0 - exp(-dt * 5.0)); up_s = Vector3.UP
			var a := yaw - look_s.x * PI * (1.0 if absf(look_s.x) > 0.05 else 0.0); var dir := Vector3(sin(a), 0, cos(a)); var pt := lerpf(pitch_s, asin(clampf(-b.z.y, -0.5, 0.5)), 1.0 - exp(-dt * 6.0)); pitch_s = pt; dir.y = tan(pt * 0.85)
			var tgt := x.origin + Vector3(0, 0.98, 0); var pos := tgt - dir.normalized() * dist + Vector3(0, 0.72 - look_s.y * 1.6, 0); var ray := PhysicsRayQueryParameters3D.create(tgt, pos, 3, [car.get_rid()]); var h := get_world_3d().direct_space_state.intersect_ray(ray)
			if not h.is_empty(): pos = h.position + (tgt - h.position).normalized() * 0.35
			global_position = pos; look_at(tgt + dir * 1.4 + Vector3(0, 0.12, 0), Vector3.UP); lean = lerpf(lean, clampf(g.x, -1.2, 1.2) * 0.014, 1.0 - exp(-dt * 4.0)); rotate_object_local(Vector3.BACK, -lean); translate_object_local(n); fov = lerpf(56.0, 74.0, k * k * 0.4 + k * 0.6) * fov_scale
		BONNET:
			global_transform = Transform3D(b * _look(0.9), x * (Car.spec.bonnet + head * 0.4 + n * 0.5)); fov = lerpf(60.0, 72.0, k) * fov_scale
		COCKPIT:
			var into := clampf(-car.angular_velocity.dot(b.y) * 0.16, -0.16, 0.16) * (0.0 if reduce_motion else 1.0); lean = lerpf(lean, into, 1.0 - exp(-dt * 3.5)); global_transform = Transform3D(b * Basis(Vector3.UP, -lean) * _look(1.0) * Basis(Vector3.BACK, -clampf(g.x, -1.3, 1.3) * 0.012), x * (Car.spec.eye + head + n * 0.35)); fov = lerpf(60.0, 68.0, k) * fov_scale
		ORBIT:
			orbit += dt * 0.055; var r: float = orbit_spec.get("r", 5.6); var a0: float = orbit_spec.get("a", 0.6) + sin(orbit) * 0.42; var hgt: float = orbit_spec.get("h", 1.15); global_position = x * Vector3(sin(a0) * r, hgt, -cos(a0) * r); look_at(x * Vector3(orbit_spec.get("ox", 0.0), 0.55, 0.0), Vector3.UP); fov = 38.0; h_offset = orbit_spec.get("shift", 0.0)
	if mode != ORBIT: h_offset = 0.0
	snap = false; RenderingServer.global_shader_parameter_set("cam_pos", global_position)
func _look(m: float) -> Basis: return Basis(Vector3.UP, -look_s.x * 2.3 * m) * Basis(Vector3.RIGHT, -look_s.y * 0.6)
