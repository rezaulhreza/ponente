class_name CarAudio extends Node
# Engine loops crossfaded by speed and load, tyres, wind, road, impacts, and the coast or hills around the car.
const RPMS := [950, 1800, 2800, 4000, 5300, 6600, 7900, 9100]
var car: Car; var cam: CameraRig; var on: Array[AudioStreamPlayer] = []; var off: Array[AudioStreamPlayer] = []; var loop := {}; var hits := {}; var shot: Array[AudioStreamPlayer] = []; var si := 0; var load_s := 0.0; var rpm_s := 950.0; var rev: AudioEffectReverb; var low: AudioEffectLowPassFilter; var wet := 0.0; var quiet := 0.0
static func setup_buses() -> void:
	if AudioServer.get_bus_index("Car") >= 0: return
	for n in ["Car", "Tyres", "World", "UI"]: var i := AudioServer.bus_count; AudioServer.add_bus(i); AudioServer.set_bus_name(i, n); AudioServer.set_bus_send(i, "Master")
	var lim := AudioEffectHardLimiter.new(); lim.ceiling_db = -0.8; AudioServer.add_bus_effect(0, lim)
	for n in ["Car", "Tyres"]:
		var i := AudioServer.get_bus_index(n); var lp := AudioEffectLowPassFilter.new(); lp.cutoff_hz = 18000; AudioServer.add_bus_effect(i, lp); var r := AudioEffectReverb.new(); r.room_size = 0.78; r.damping = 0.32; r.wet = 0.0; r.dry = 1.0; r.predelay_msec = 24; AudioServer.add_bus_effect(i, r)
static func volume(bus: String, v: float) -> void: AudioServer.set_bus_volume_db(AudioServer.get_bus_index(bus), linear_to_db(maxf(v, 0.0001)))
func _mk(n: String, bus: String, play := true) -> AudioStreamPlayer: var p := AudioStreamPlayer.new(); p.stream = load("res://assets/audio/%s.wav" % n); p.bus = bus; p.volume_db = -80.0; add_child(p); (p.play(randf() * p.stream.get_length()) if play else p.stop()); return p
func _ready() -> void:
	setup_buses()
	for r in RPMS: on.append(_mk("eng_on_%d" % r, "Car")); off.append(_mk("eng_off_%d" % r, "Car"))
	for k in [["squeal", "Tyres"], ["scrape", "Tyres"], ["gravel", "Tyres"], ["road", "Tyres"], ["wind", "World"], ["sea", "World"], ["hills", "World"]]: loop[k[0]] = _mk(k[0], k[1])
	for k in ["steel", "stone", "wood"]: hits[k] = [0, 1, 2].map(func(i): return load("res://assets/audio/hit_%s_%d.wav" % [k, i]))
	for i in 5: var p := AudioStreamPlayer.new(); p.bus = "Tyres"; add_child(p); shot.append(p)
	car.impact.connect(func(s, _p, kind): play(hits[{col_steel = "steel", tree = "wood"}.get(kind, "stone")].pick_random(), clampf(s * 0.32, 0.05, 1.0), randf_range(0.88, 1.12)))
	car.shifted.connect(func(_g, up): play(load("res://assets/audio/shift.wav"), 0.30, 1.06 if up else 0.94))
func play(st: AudioStream, v: float, pitch := 1.0) -> void: si = (si + 1) % shot.size(); var p := shot[si]; p.stream = st; p.volume_db = linear_to_db(v); p.pitch_scale = pitch; p.play()
func _v(p: AudioStreamPlayer, v: float) -> void: p.volume_db = linear_to_db(maxf(v, 0.0001))
func _process(dt: float) -> void:
	if car.wheels.is_empty(): return
	var k := 1.0 - exp(-dt * 22.0); rpm_s = lerpf(rpm_s, car.rpm, 1.0 - exp(-dt * 40.0)); var ld := car.eng_throttle * (0.0 if car.limiter > 0.0 else 1.0); load_s = lerpf(load_s, ld, k); var cock := cam != null and cam.mode == CameraRig.COCKPIT; var g := 1.0 - quiet
	var idx := 0
	while idx < RPMS.size() - 2 and rpm_s > RPMS[idx + 1]: idx += 1
	var f := clampf((rpm_s - RPMS[idx]) / float(RPMS[idx + 1] - RPMS[idx]), 0.0, 1.0); var lvl := lerpf(0.42, 1.0, clampf(rpm_s / 8500.0, 0.0, 1.0)) * g
	for i in RPMS.size():
		var w := cos(f * PI * 0.5) if i == idx else sin(f * PI * 0.5) if i == idx + 1 else 0.0; var pt := clampf(rpm_s / RPMS[i], 0.4, 2.2)
		_v(on[i], w * lvl * sqrt(load_s) * 0.80); _v(off[i], w * lvl * sqrt(1.0 - load_s) * 0.50)
		if w > 0.0: on[i].pitch_scale = pt; off[i].pitch_scale = pt
	var sq := 0.0; var gr := 0.0; var pitch := 0.0
	for w in car.wheels:
		if not w.hit: continue
		if w.surf == "road" or w.surf == "solid": var q := clampf((w.scrub - 1.2) * 0.085, 0.0, 0.5) + clampf((w.slip - 0.72) * 0.16, 0.0, 0.10) * clampf(car.speed * 0.08, 0.0, 1.0); sq += q; pitch += q * clampf(0.86 + w.load / 26000.0 + absf(w.vx) * 0.0016, 0.8, 1.3)
		else: gr += clampf((absf(w.vx) + w.scrub) * 0.020, 0.0, 0.40)
	loop.squeal.pitch_scale = clampf(pitch / sq if sq > 0.01 else 1.0, 0.75, 1.35); var cur := db_to_linear(loop.squeal.volume_db); _v(loop.squeal, lerpf(cur, clampf(sq, 0.0, 0.62) * g, 1.0 - exp(-dt * 16.0))); _v(loop.gravel, clampf(gr, 0.0, 0.8) * g)
	var v := car.speed; _v(loop.road, clampf(v / 62.0, 0.0, 1.0) * 0.42 * g); loop.road.pitch_scale = 0.75 + v / 95.0; _v(loop.wind, pow(clampf(v / 78.0, 0.0, 1.0), 1.7) * 0.75 * g); loop.wind.pitch_scale = 0.82 + v / 150.0
	var sc: int = car.hits.get("scrape", -100); var sv := clampf(v * 0.028, 0.0, 0.55) if car.tick - sc < 6 else 0.0; _v(loop.scrape, lerpf(db_to_linear(loop.scrape.volume_db), sv * g, 1.0 - exp(-dt * 18.0)))
	var tun: bool = car.where.get("tunnel", false); wet = move_toward(wet, 0.42 if tun else 0.0, dt * 1.6); var y := car.global_position.y; var out := (0.12 if tun else 1.0) * clampf(1.0 - v / 45.0, 0.12, 1.0); _v(loop.sea, clampf(1.0 - y / 75.0, 0.05, 1.0) * 0.34 * out); _v(loop.hills, clampf(y / 60.0, 0.12, 1.0) * 0.14 * out)
	for n in ["Car", "Tyres"]: var b := AudioServer.get_bus_index(n); var lp: AudioEffectLowPassFilter = AudioServer.get_bus_effect(b, 0); lp.cutoff_hz = lerpf(lp.cutoff_hz, 5200.0 if cock and n == "Tyres" else 9500.0 if cock else 18000.0, k); (AudioServer.get_bus_effect(b, 1) as AudioEffectReverb).wet = wet
