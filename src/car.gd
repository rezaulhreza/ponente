class_name Car extends RigidBody3D
# Rear-wheel-drive sports car. Sprung wheels on rays, combined-slip tyres with load sensitivity and relaxation,
# anti-roll bars, limited-slip differential, engine and clutch solved implicitly with wheel spin. SI units, forward is -Z.
signal shifted(gear: int, up: bool)
signal impact(strength: float, at: Vector3, kind: String)

static var spec: Dictionary = Specs.pick()
static var HUB: Array = spec.hub; static var RADIUS: float = spec.radius; static var MASS: float = spec.mass; static var FRONT_SHARE: float = spec.front; static var WHEEL_I: float = spec.wheel_i; static var ENGINE_I: float = spec.engine_i
static var SPRING := [spec.spring[0], spec.spring[0], spec.spring[1], spec.spring[1]]; static var BUMP := [spec.bump[0], spec.bump[0], spec.bump[1], spec.bump[1]]; static var REBOUND := [spec.rebound[0], spec.rebound[0], spec.rebound[1], spec.rebound[1]]
static var ARB: Array = spec.arb; static var RATIOS: Array = spec.ratios; static var FINAL: float = spec.final; static var TORQUE: Array = spec.torque; static var IDLE: float = spec.idle; static var REDLINE: float = spec.redline; static var TOP_GEAR: int = spec.ratios.size() - 2
static var BRAKE_F: float = spec.brake[0]; static var BRAKE_R: float = spec.brake[1]; static var FZ: float = spec.hub[0].z; static var RZ: float = spec.hub[2].z; static var WB: float = RZ - FZ; static var GRIP: float = spec.grip
const G := 9.81; const DROOP := 0.10; const TRAVEL := 0.055; const STOP_K := 330000.0; const CLUTCH_MAX := 1100.0; const MAX_STEER := 0.63; const SUB := 4; const HAND := 3800.0
# surface: share of the tyre grip, rolling resistance, bump height (m), bump wavelength (m)
const SURF := {road = [1.0, 0.012, 0.0012, 1.3], gravel = [0.62, 0.045, 0.010, 0.9], terrain = [0.52, 0.075, 0.022, 1.6], solid = [0.82, 0.015, 0.0, 1.0]}

class Wheel:
	var omega := 0.0; var defl := 0.0; var hit := false; var load := 0.0; var pos := Vector3.ZERO; var normal := Vector3.UP; var slip := 0.0; var sx := 0.0; var sy := 0.0
	var surf := "road"; var fx := 0.0; var fy := 0.0; var vx := 0.0; var vy := 0.0; var spin := 0.0; var steer := 0.0; var locked := false; var scrub := 0.0; var brake_heat := 0.0

# driver inputs, written by whoever drives (player or autopilot)
var throttle := 0.0; var brake := 0.0; var steer_in := 0.0; var handbrake := 0.0; var clutch := 0.0      # clutch: 1 = pedal down
var wheel_steer := false                    # true: steer_in maps straight to the road wheels, no assistance
var manual_clutch := false; var automatic := true; var abs_on := true; var tc_level := 1; var stability := true; var steer_help := 0.55
var frozen := false                         # hold the car on the grid
var gear := 1; var rpm := IDLE; var omega_e := IDLE * TAU / 60.0; var eng_throttle := 0.0; var load_f := 0.0; var limiter := 0.0; var shift_t := 0.0; var want_gear := 1; var stalled := false
var wheels: Array[Wheel] = []; var steer := 0.0; var speed := 0.0; var fwd_speed := 0.0; var beta := 0.0; var align := 0.0; var rack := 0.0; var g_force := Vector3.ZERO; var tc_cut := 0.0; var abs_active := false; var airborne := 0.0; var road_buzz := 0.0
var world: World; var hint := -1; var where := {}; var tick := 0; var rev_hold := 0.0; var auto_hold := 0.0; var last_v := Vector3.ZERO; var odo := 0.0; var hits := {}; var shift_dir := 0

func _ready() -> void:
	mass = MASS; center_of_mass_mode = CENTER_OF_MASS_MODE_CUSTOM; center_of_mass = Vector3(0, spec.cog, FZ + WB * (1.0 - FRONT_SHARE)); inertia = spec.inertia; can_sleep = false; gravity_scale = 1.0; linear_damp = 0.0; angular_damp = 0.02; linear_damp_mode = DAMP_MODE_REPLACE; angular_damp_mode = DAMP_MODE_REPLACE
	contact_monitor = true; max_contacts_reported = 6; continuous_cd = true; collision_layer = 4; collision_mask = 3; var pm := PhysicsMaterial.new(); pm.friction = 0.28; pm.bounce = 0.08; physics_material_override = pm
	for i in 4: wheels.append(Wheel.new())
	for h in spec.hull: _hull(h[0], h[1], h[2], h[3])
func _hull(prof: Array, y0: float, y1: float, top: float) -> void:
	var pts := PackedVector3Array(); var n := prof.size()
	for i in n:
		var p: Vector2 = prof[i]; var zt := p.y * (0.93 if i == 0 or i == n - 1 else 1.0)
		for s in [-1, 1]: pts.append(Vector3(p.x * s, lerpf(y0, y1, 0.35), p.y)); pts.append(Vector3(p.x * s * 0.94, y0, p.y * 0.98)); pts.append(Vector3(p.x * s * top, y1, zt))
	var sh := ConvexPolygonShape3D.new(); sh.points = pts; var c := CollisionShape3D.new(); c.shape = sh; add_child(c)

static func torque_at(r: float) -> float:
	for i in range(1, TORQUE.size()):
		if r < TORQUE[i][0]: return lerpf(TORQUE[i - 1][1], TORQUE[i][1], (r - TORQUE[i - 1][0]) / (TORQUE[i][0] - TORQUE[i - 1][0]))
	return TORQUE[-1][1]
static func gear_speed(g: int, r: float) -> float: return r * TAU / 60.0 / absf(RATIOS[g + 1] * FINAL) * RADIUS if g != 0 else 0.0

func place(t: Transform3D) -> void:
	PhysicsServer3D.body_set_state(get_rid(), PhysicsServer3D.BODY_STATE_TRANSFORM, t); global_transform = t; linear_velocity = Vector3.ZERO; angular_velocity = Vector3.ZERO; last_v = Vector3.ZERO; reset_physics_interpolation()
	for w in wheels: w.omega = 0.0; w.sy = 0.0; w.sx = 0.0; w.defl = 0.0; w.slip = 0.0; w.scrub = 0.0
	gear = 1; want_gear = 1; shift_t = 0.0; omega_e = IDLE * TAU / 60.0; steer = 0.0; hint = -1; stalled = false; rev_hold = 0.0; hits.clear()

func shift(d: int) -> void:
	if shift_t > 0.0: return
	set_gear(clampi(gear + d, -1, TOP_GEAR))
func set_gear(g: int) -> bool:
	if g == gear or (shift_t > 0.0 and g == want_gear): return true
	if g > 0 and gear_speed(g, REDLINE + 500.0) < fwd_speed: return false      # would over-rev
	if g == -1 and fwd_speed > 1.5: return false
	if g > 0 and fwd_speed < -1.5: return false
	shift_dir = signi(g - gear); want_gear = g; shift_t = 0.13 if g > gear else 0.17
	if gear == 0 or g == 0: shift_t = 0.06
	shifted.emit(g, g > gear); return true

func _auto_box(dt: float) -> void:
	auto_hold = maxf(auto_hold - dt, 0.0)
	if throttle < 0.08 and brake > 0.4 and fwd_speed < 0.5 and gear > 0 and not frozen: rev_hold += dt
	else: rev_hold = 0.0
	if rev_hold > 0.35: set_gear(-1); return
	if gear <= 0:
		if gear == 0 or (throttle > 0.1 and brake < 0.1 and fwd_speed > -1.4): set_gear(1)
		return
	if shift_t > 0.0 or auto_hold > 0.0: return
	var wheelspin := maxf(wheels[2].sx, wheels[3].sx) > 0.16; var r := fwd_speed / RADIUS * absf(RATIOS[gear + 1] * FINAL) * 60.0 / TAU
	var up := lerpf(3300.0, REDLINE - 300.0, clampf(eng_throttle * 1.15 - 0.1 + brake, 0.0, 1.0))
	if gear < TOP_GEAR and (r > up or (rpm > REDLINE - 120.0 and r > 5200.0)) and not wheelspin and absf(beta) < 0.25: set_gear(gear + 1); auto_hold = 0.55
	elif gear > 1:
		var rl: float = r * RATIOS[gear] / RATIOS[gear + 1]; var dn := lerpf(2100.0, REDLINE * 0.70, clampf(maxf(eng_throttle * 1.1 - 0.15, brake * 0.95), 0.0, 1.0))
		if rl < minf(dn * 1.32, REDLINE - 900.0) and r < dn: set_gear(gear - 1); auto_hold = 0.28

func _physics_process(dt: float) -> void:
	var st := PhysicsServer3D.body_get_direct_state(get_rid())
	if st == null: return
	tick += 1; var xf := st.transform; var b := xf.basis; var up := b.y; var fw := -b.z; var rt := b.x; var com := b * center_of_mass; var v := st.linear_velocity; var av := st.angular_velocity
	speed = v.length(); fwd_speed = v.dot(fw); beta = atan2(v.dot(rt), maxf(absf(fwd_speed), 2.0)) if speed > 2.0 else 0.0; odo += speed * dt
	var acc := (v - last_v) / dt; last_v = v; g_force = g_force.lerp(b.inverse() * acc / G, 1.0 - exp(-dt * 14.0))
	if world: where = world.locate(xf.origin, hint); hint = where.i
	var thr := throttle; var brk := brake; var hb := handbrake
	if automatic: _auto_box(dt)
	if automatic and gear == -1: thr = brake; brk = throttle
	if frozen: thr = throttle; brk = 1.0; hb = 1.0
	# steering
	var target := 0.0
	if wheel_steer: target = clampf(steer_in, -1.0, 1.0) * MAX_STEER; steer = target
	else:
		var vv := maxf(speed, 1.0); var lim := minf(MAX_STEER, 0.135 + atan(WB * 11.5 / (vv * vv))); target = steer_in * lim
		if steer_help > 0.0 and speed > 5.0 and fwd_speed > 0.0: var bf := atan2(v.dot(rt) + av.dot(up) * FZ, absf(fwd_speed)); target += clampf(bf, -0.55, 0.55) * steer_help * smoothstep(0.02, 0.12, absf(bf))
		target = clampf(target, -MAX_STEER, MAX_STEER); steer = move_toward(steer, target, dt * lerpf(4.2, 2.3, clampf(speed / 50.0, 0.0, 1.0)))
	# contact and suspension
	var space := st.get_space_state(); var q := PhysicsRayQueryParameters3D.new(); q.collision_mask = 1; q.exclude = [get_rid()]; var grounded := 0; var old := [0.0, 0.0, 0.0, 0.0]
	for i in 4:
		var w := wheels[i]; var h: Vector3 = xf * HUB[i]; q.from = h + up * 0.5; q.to = h - up * (RADIUS + DROOP); old[i] = w.defl; var r := space.intersect_ray(q)
		if r.is_empty(): w.hit = false; w.defl = move_toward(w.defl, -DROOP, dt * 3.0); w.load = 0.0; continue
		w.hit = true; grounded += 1; w.pos = r.position; w.normal = r.normal; var sf: String = r.collider.get_meta("surf", "terrain") if r.collider else "terrain"
		if sf == "road" and world and absf(world.locate(w.pos, hint).lat) > world.half_width + 0.1 and not where.get("tunnel", false): sf = "gravel"
		w.surf = sf if SURF.has(sf) else "solid"; var sp: Array = SURF[w.surf]; var ph: float = (w.pos.x * 1.7 + w.pos.z * 2.3) / sp[3]
		var bump: float = sp[2] * (sin(ph * 2.1) + 0.6 * sin(ph * 5.3 + 1.0) + 0.4 * sin(ph * 11.7 + i)) * clampf(speed / 4.0, 0.0, 1.0); w.defl = 0.5 + RADIUS - (q.from - w.pos).length() + bump
	airborne = airborne + dt if grounded == 0 else 0.0
	var force := Vector3.ZERO; var torque := Vector3.ZERO; var sum_sat := 0.0; var buzz := 0.0
	for i in 4:
		var w := wheels[i]
		if not w.hit: w.fx = 0.0; w.fy = 0.0; continue
		var stat := MASS * G * (FRONT_SHARE if i < 2 else 1.0 - FRONT_SHARE) * 0.5; var vd := clampf((w.defl - old[i]) / dt, -3.0, 3.0); var other := wheels[i ^ 1]
		var f: float = stat + SPRING[i] * w.defl + (BUMP[i] if vd > 0.0 else REBOUND[i]) * vd + ARB[i >> 1] * (w.defl - maxf(other.defl, -DROOP))
		if w.defl > TRAVEL: f += STOP_K * (w.defl - TRAVEL)
		w.load = clampf(f, 0.0, 26000.0); buzz += absf(vd) * (0.6 if i < 2 else 0.4)
	road_buzz = lerpf(road_buzz, buzz, 0.3)
	# wheel frames
	var dirs: Array[Vector3] = []; var lats: Array[Vector3] = []; var mu := [1.0, 1.0, 1.0, 1.0]
	for i in 4:
		var w := wheels[i]; var ack := 0.0
		if i < 2: ack = steer * (1.0 + (0.07 if (i == 1) == (steer > 0.0) else -0.05) * absf(steer) / MAX_STEER)
		w.steer = ack; var d := fw.rotated(up, -ack)
		if w.hit: d = (d - w.normal * d.dot(w.normal)).normalized()
		dirs.append(d); lats.append(d.cross(w.normal if w.hit else up).normalized())
		if w.hit:
			var vp := st.get_velocity_at_local_position(w.pos - xf.origin); w.vx = vp.dot(d); w.vy = vp.dot(lats[i]); mu[i] = GRIP * SURF[w.surf][0] * (1.0 - 0.055 * (w.load / (MASS * 2.5) - 1.0)) * (1.0 if i < 2 else 1.045)
		else: w.vx = fwd_speed; w.vy = 0.0
	# gearbox, throttle, clutch
	if shift_t > 0.0:
		shift_t -= dt
		if shift_t <= 0.0: gear = want_gear
	var ratio: float = RATIOS[gear + 1] * FINAL if shift_t <= 0.0 else 0.0; var in_w := (wheels[2].omega + wheels[3].omega) * 0.5; var in_rpm: float = absf(in_w * (RATIOS[gear + 1] * FINAL)) * 60.0 / TAU
	var rs := maxf(wheels[2].sx, wheels[3].sx); tc_cut = 0.0
	if gear < 0: rs = maxf(-wheels[2].sx, -wheels[3].sx)
	if tc_level > 0 and gear != 0 and speed > 1.5 and handbrake < 0.3: var allow := 0.13 if tc_level == 1 else 0.085; tc_cut = clampf((rs - allow) * (5.0 if tc_level == 1 else 9.0), 0.0, 0.85)
	var slide := 0.21 if tc_level == 2 else 0.62      # Sport lets the car drift
	if stability and speed > 9.0 and absf(beta) > slide and handbrake < 0.2: tc_cut = maxf(tc_cut, clampf((absf(beta) - slide) * 3.0, 0.0, 0.7))
	var et := thr * (1.0 - tc_cut)
	if shift_t > 0.0:
		et = 0.0
		if shift_dir < 0 and want_gear != 0: var tgt := absf(in_w * RATIOS[want_gear + 1] * FINAL); et = clampf((tgt - omega_e) * 0.03, 0.0, 1.0)
	eng_throttle = lerpf(eng_throttle, et, 1.0 - exp(-dt * 28.0)); rpm = omega_e * 60.0 / TAU
	if rpm > REDLINE: limiter = 0.055
	limiter = maxf(limiter - dt, 0.0); var cap := 0.0
	if gear != 0 and shift_t <= 0.0:
		if manual_clutch: cap = CLUTCH_MAX * pow(clampf(1.0 - clutch * 1.15 + 0.05, 0.0, 1.0), 1.6)
		else:
			cap = CLUTCH_MAX * smoothstep(1300.0, 6600.0, rpm)
			if in_rpm > 1150.0 and absf(rpm - in_rpm) < 900.0: cap = CLUTCH_MAX
			elif in_rpm > 1500.0 and rpm < in_rpm: cap = maxf(cap, CLUTCH_MAX * 0.4)      # take up drive again after the clutch was open
			if in_rpm < 1000.0 and thr < 0.05: cap = 0.0
			cap *= 1.0 - clampf(clutch, 0.0, 1.0)
		if handbrake > 0.5 and not manual_clutch: cap *= 0.0 if in_rpm < 2600.0 else 0.25
	if manual_clutch and rpm < 420.0: stalled = true
	if stalled and (clutch > 0.6 or not manual_clutch or gear == 0): stalled = false; omega_e = IDLE * TAU / 60.0
	# implicit solve of engine, clutch, differential and both driven wheels
	var h := dt / SUB; var sxs := [0.0, 0.0, 0.0, 0.0]; var sys := [0.0, 0.0, 0.0, 0.0]; abs_active = false
	var bt := [brk * BRAKE_F, brk * BRAKE_F, brk * BRAKE_R + hb * HAND, brk * BRAKE_R + hb * HAND]
	for k in SUB:
		var S := [0.0, 0.0, 0.0, 0.0]
		for i in 4:
			var w := wheels[i]
			if not w.hit or w.load < 1.0: w.slip = 0.0; w.sx = 0.0; continue
			var D := maxf(maxf(absf(w.vx), absf(w.omega * RADIUS)), 3.0); var px := 0.105; var py := 0.142 if i < 2 else 0.132; w.sx = (w.omega * RADIUS - w.vx) / D
			w.sy += (-w.vy / D - w.sy) * minf(1.0, h * maxf(absf(w.vx), 4.0) / 0.22); var a := w.sx / px; var c := w.sy / py; var rho := sqrt(a * a + c * c); w.slip = rho
			var fr: float = mu[i] * w.load * (sin(1.38 * atan(2.16 * rho)) / rho if rho > 0.002 else 2.98); S[i] = fr / px / D; sys[i] += fr * c / SUB
		var fric := (16.0 + rpm * 0.0072) if not stalled else 60.0; var te := lerpf(-fric, torque_at(rpm), clampf(eng_throttle, 0.0, 1.0))
		if limiter > 0.0 or stalled: te = -fric
		elif omega_e < IDLE * TAU / 60.0: te += (IDLE * TAU / 60.0 - omega_e) * 4.0
		var wl := wheels[2]; var wr := wheels[3]; var al: float = WHEEL_I + h * S[2] * RADIUS * RADIUS; var ar: float = WHEEL_I + h * S[3] * RADIUS * RADIUS; var bl: float = WHEEL_I * wl.omega + h * S[2] * RADIUS * wl.vx; var br: float = WHEEL_I * wr.omega + h * S[3] * RADIUS * wr.vx
		var gr := ratio * 0.5; var tc := 0.0; var be := ENGINE_I * omega_e + h * te
		var lock: float = 55.0 + 0.32 * absf(load_f) * absf(ratio); var kd: float = h * lock / maxf(absf(wl.omega - wr.omega), 1.2)
		# unknown wheel speeds with clutch torque tc: solve once for tc = 0 and once for unit tc, then find tc that locks the clutch
		var A := al + kd; var Bq := ar + kd; var det := A * Bq - kd * kd; var l0 := (bl * Bq + kd * br) / det; var r0 := (br * A + kd * bl) / det; var l1 := h * gr * (Bq + kd) / det; var r1 := h * gr * (A + kd) / det
		if ratio != 0.0 and cap > 0.0:
			var gap := be / ENGINE_I - ratio * 0.5 * (l0 + r0); var den := h / ENGINE_I + ratio * 0.5 * (l1 + r1); tc = clampf(gap / den, -cap, cap)
		wl.omega = l0 + l1 * tc; wr.omega = r0 + r1 * tc; omega_e = maxf((be - h * tc) / ENGINE_I, 0.0); load_f = lerpf(load_f, tc, 0.4)
		for i in 2: var w := wheels[i]; w.omega = (WHEEL_I * w.omega + h * S[i] * RADIUS * w.vx) / (WHEEL_I + h * S[i] * RADIUS * RADIUS)
		for i in 4:
			var w := wheels[i]; var I: float = WHEEL_I + h * S[i] * RADIUS * RADIUS; var t: float = bt[i]
			if abs_on and w.vx > 2.5 and w.sx < -0.115 and not (i > 1 and hb > 0.2): t *= clampf(1.0 - (-w.sx - 0.115) * 11.0, 0.12, 1.0); abs_active = abs_active or brk > 0.1
			t += SURF[w.surf][1] * w.load * RADIUS; var need := w.omega * I / h
			if absf(need) <= t: w.omega = 0.0
			else: w.omega -= signf(need) * t * h / I
			sxs[i] += S[i] * (w.omega * RADIUS - w.vx) / SUB
	# sum up tyre forces
	for i in 4:
		var w := wheels[i]
		if not w.hit: w.scrub = 0.0; continue
		w.fx = sxs[i]; w.fy = sys[i]; var top: float = mu[i] * w.load * 1.05; var m := Vector2(w.fx, w.fy).length()
		if m > top: w.fx *= top / m; w.fy *= top / m
		w.locked = absf(w.omega) < 1.0 and absf(w.vx) > 3.0; var F := w.normal * w.load + dirs[i] * w.fx + lats[i] * w.fy; var arm := w.pos - xf.origin - com; force += F; torque += arm.cross(F)
		w.scrub = Vector2(w.omega * RADIUS - w.vx, w.vy).length() * smoothstep(0.75, 1.5, w.slip)
		if i < 2: sum_sat += w.fy * (0.017 + 0.034 * clampf(1.0 - w.slip * 0.8, -0.1, 1.0))
	align = lerpf(align, sum_sat, 0.5); rack = align / 175.0          # about -1..1 at the limit of grip
	# aerodynamics
	force += -v * speed * float(spec.drag)
	if grounded > 0: var q2 := fwd_speed * fwd_speed; var df: Vector3 = -up * q2 * spec.down[0]; var dr: Vector3 = -up * q2 * spec.down[1]; force += df + dr; torque += (b * (Vector3(0, spec.cog, FZ) - center_of_mass)).cross(df) + (b * (Vector3(0, spec.cog, RZ) - center_of_mass)).cross(dr)
	if stability and grounded >= 3 and speed > 9.0 and handbrake < 0.2 and not wheel_steer: var yr := av.dot(up); var ref := -steer * fwd_speed / (WB * (1.0 + 0.0021 * speed * speed)); torque += up * clampf((ref - yr) * 1500.0, -1100.0, 1100.0)
	if grounded == 0: torque -= av * 260.0
	if speed < 0.25 and thr < 0.05 and grounded >= 3 and (brk > 0.05 or automatic): force += -v * MASS * 20.0 - _slope(up) * MASS * G; torque -= av * 9000.0     # holds still on a slope
	st.apply_central_force(force); st.apply_torque(torque); _contacts(st, v)
func _slope(up: Vector3) -> Vector3: return Vector3.DOWN - up * Vector3.DOWN.dot(up)
func _contacts(st: PhysicsDirectBodyState3D, v: Vector3) -> void:
	for i in st.get_contact_count():
		var j := st.get_contact_impulse(i).length() / MASS; var o := st.get_contact_collider_object(i); var kind: String = o.get_meta("surf", "solid") if o else "solid"; var at := st.get_contact_collider_position(i); var last: int = hits.get(kind, -1000)
		if j > 0.12 and tick - last > 14: hits[kind] = tick; impact.emit(j, at, kind)
		elif v.length() > 3.0: hits["scrape"] = tick; hits["scrape_at"] = at; hits["scrape_kind"] = kind
