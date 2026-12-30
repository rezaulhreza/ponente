class_name Autopilot extends RefCounted
# Drives the car round the circuit. Used for the menu backdrop, the attract drive and automated test laps.
var car: Car; var world: World; var pace := 1.0; var speed_at := PackedFloat32Array(); var line := PackedFloat32Array()
func _init(c: Car, w: World, p := 1.0) -> void:
	car = c; world = w; pace = p; var n := w.n; speed_at.resize(n); line.resize(n); var k := PackedFloat32Array(); k.resize(n)
	for i in n: k[i] = w.road[i * w.cols + 5]
	for i in n:   # drift to the inside of each bend, wide before it
		var s := 0.0; var o := 0.0
		for j in range(-9, 10): s += k[posmod(i + j, n)]
		for j in range(-34, 35): o += k[posmod(i + j, n)]
		line[i] = clampf(s / 19.0 * 95.0 - o / 69.0 * 60.0, -1.9, 1.9)
	for i in n:
		var m := 0.0
		for j in range(-3, 4): m = maxf(m, absf(k[posmod(i + j, n)]))
		speed_at[i] = minf(sqrt(8.6 * p * p / maxf(m, 0.0008)), 62.0 * p)
	for q in 2:
		for i in range(n - 1, -1, -1): var j := (i + 1) % n; speed_at[i] = minf(speed_at[i], sqrt(speed_at[j] * speed_at[j] + 2.0 * 6.6 * p * w.ds))
func drive() -> void:
	if car.where.is_empty(): return
	var v := maxf(car.fwd_speed, 0.0); var s: float = car.where.s; var look := 5.5 + v * 0.42; var a := world.at(s + look); var li := int(fposmod(s + look, world.length) / world.ds) % world.n; var p: Vector3 = a.pos + a.right * line[li]
	var l := car.global_transform.affine_inverse() * p; car.steer_in = 0.0; car.wheel_steer = true; var d := maxf(Vector2(l.x, l.z).length(), 3.0); var want := atan(Car.WB * 2.0 * (l.x / d) / d * 1.12)
	car.steer_in = clampf(lerpf(car.steer_in, want / Car.MAX_STEER, 1.0) + clampf(car.beta, -0.3, 0.3) * 0.5, -1.0, 1.0)
	var t := speed_at[int(fposmod(s + v * 0.12, world.length) / world.ds) % world.n]; var e := t - v; car.throttle = clampf(e * 0.35 + 0.12, 0.0, 1.0); car.brake = clampf(-e * 0.28 - 0.05, 0.0, 1.0); car.handbrake = 0.0; car.clutch = 0.0
	if car.brake > 0.02: car.throttle = 0.0
