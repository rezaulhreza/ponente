class_name Specs
# Figures for each car the game can load. The first one whose model is present is used.
const F458 := {
	name = "Ferrari 458 Spider", model = "res://assets/car/f458/car.glb", kind = "f458", mass = 1565.0, front = 0.42, cog = 0.45, radius = 0.357, wheel_i = 1.45, engine_i = 0.13,
	hub = [Vector3(-0.835, 0.357, -1.155), Vector3(0.835, 0.357, -1.155), Vector3(-0.822, 0.357, 1.495), Vector3(0.822, 0.357, 1.495)],
	spring = [62000.0, 84000.0], bump = [4600.0, 5800.0], rebound = [6700.0, 8300.0], arb = [34000.0, 21000.0], brake = [2500.0, 1250.0], inertia = Vector3(1980, 2180, 540),
	ratios = [-2.79, 0.0, 3.08, 2.19, 1.63, 1.29, 1.03, 0.84, 0.69], final = 5.14, idle = 950.0, redline = 9000.0,
	torque = [[0.0, 150.0], [1000.0, 300.0], [2000.0, 390.0], [3000.0, 440.0], [4000.0, 475.0], [5000.0, 510.0], [6000.0, 540.0], [7000.0, 530.0], [8000.0, 505.0], [9000.0, 445.0], [9400.0, 340.0]],
	drag = 0.40, down = [0.17, 0.28], grip = 1.27, eye = Vector3(-0.355, 1.005, 0.14), bonnet = Vector3(0, 1.02, -1.15), steer_axis = Vector3(0, 0.35, 0.94), lock = 2.6,
	hull = [[[Vector2(0.80, -2.26), Vector2(0.95, -1.6), Vector2(0.96, 1.7), Vector2(0.88, 2.24)], 0.20, 0.68, 0.92], [[Vector2(0.70, -1.0), Vector2(0.72, -0.2), Vector2(0.74, 0.7), Vector2(0.70, 1.7)], 0.64, 1.21, 0.76]]}
const CONCEPT := {
	name = "CarConcept", model = "res://assets/car/car.glb", kind = "concept", mass = 1390.0, front = 0.47, cog = 0.46, radius = 0.384, wheel_i = 1.35, engine_i = 0.17,
	hub = [Vector3(-0.976, 0.384, -1.485), Vector3(0.976, 0.384, -1.485), Vector3(-0.982, 0.384, 1.314), Vector3(0.982, 0.384, 1.314)],
	spring = [52000.0, 60000.0], bump = [4300.0, 4700.0], rebound = [6300.0, 6700.0], arb = [30000.0, 17000.0], brake = [2350.0, 1080.0], inertia = Vector3(1950, 2150, 520),
	ratios = [-3.2, 0.0, 3.15, 2.20, 1.65, 1.30, 1.06, 0.87], final = 4.25, idle = 950.0, redline = 8250.0,
	torque = [[0.0, 120.0], [900.0, 260.0], [2000.0, 355.0], [3500.0, 430.0], [5200.0, 478.0], [6800.0, 468.0], [8000.0, 425.0], [8600.0, 330.0]],
	drag = 0.42, down = [0.40, 0.55], grip = 1.17, eye = Vector3(0, 0.965, -0.22), bonnet = Vector3(0, 1.0, -1.62), steer_axis = Vector3(0, 0.3615, 0.9324), lock = 1.85,
	hull = [[[Vector2(0.98, -2.36), Vector2(1.10, -1.7), Vector2(1.12, 1.6), Vector2(1.02, 1.93)], 0.20, 0.62, 0.90], [[Vector2(0.80, -1.5), Vector2(0.86, -0.4), Vector2(0.88, 0.7), Vector2(0.86, 1.6)], 0.60, 1.13, 0.80]]}
static func pick() -> Dictionary:
	for s: Dictionary in [F458, CONCEPT]:
		if ResourceLoader.exists(s.model): return s
	return CONCEPT
