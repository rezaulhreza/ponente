shader_type canvas_item;
// Rev counter and pedal bars in one quad. Units are interface pixels from the centre of the dial.
uniform float rev = 0.0; uniform float red = 0.9; uniform float hot = 0.0; uniform float throttle = 0.0; uniform float brake = 0.0;
const float A0 = 2.44346; const float SW = 4.04916; const float R = 104.0;
const vec3 INK = vec3(0.96, 0.96, 0.94); const vec3 HOT = vec3(0.98, 0.30, 0.10);
void fragment() {
	vec2 p = UV * vec2(300.0, 260.0) - vec2(130.0, 130.0); float px = fwidth(p.x) * 0.75; float d = length(p); float a = mod(atan(p.y, p.x) - A0, TAU) / SW; float in_arc = step(a, 1.0); vec3 ink = mix(INK, HOT, hot);
	vec3 col = vec3(0.0); float al = 0.0;      // premultiplied
	#define PUT(k, m) { float q = clamp(m, 0.0, 1.0); col = col * (1.0 - q) + (k) * q; al = al * (1.0 - q) + q; }
	PUT(vec3(0.0), in_arc * smoothstep(6.5 + px, 6.5 - px, abs(d - R)) * 0.42)
	PUT(HOT, in_arc * step(red, a) * smoothstep(2.5 + px, 2.5 - px, abs(d - R)) * 0.55)
	PUT(ink, in_arc * step(a, rev) * smoothstep(2.5 + px, 2.5 - px, abs(d - R)))
	float t = a * 10.0; float side = abs(t - round(t)) * SW * 0.1 * d; PUT(INK, step(a, 1.01) * smoothstep(1.0 + px, 1.0 - px, side) * smoothstep(2.5 + px, 2.5 - px, abs(d - (R - 10.5))) * 0.72)
	float ns = abs(a - rev) * SW * d; PUT(ink, smoothstep(1.5 + px, 1.5 - px, ns) * smoothstep(10.5 + px, 10.5 - px, abs(d - (R - 5.5))))
	for (int i = 0; i < 2; i++) { vec2 b = p - vec2(130.0 + float(i) * 9.0, 46.0); float w = smoothstep(2.0 + px, 2.0 - px, abs(b.x)) * step(b.y, 0.0) * step(-104.0, b.y); PUT(vec3(0.0), w * 0.42) PUT(i == 0 ? INK : HOT, w * step(-104.0 * (i == 0 ? throttle : brake), b.y)) }
	COLOR = vec4(al > 0.0 ? col / al : vec3(0.0), al);
}
