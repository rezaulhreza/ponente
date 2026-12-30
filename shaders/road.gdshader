shader_type spatial;
render_mode cull_back, diffuse_lambert;
#include "lit.gdshaderinc"
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D fine_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D fine_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D worn_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : filter_linear_mipmap_anisotropic, repeat_enable;
uniform float half_width = 4.6;
uniform float track_len = 4600.0;
varying vec3 wp;
float band(float x, float c, float hw) { float f = fwidth(x) * 0.75 + 0.004; return smoothstep(hw + f, hw - f, abs(x - c)); }
void vertex() { wp = VERTEX; }
void fragment() {
	float x = UV.x; float s = UV.y; float ax = abs(x);
	vec2 tuv = vec2(x, s);
	vec4 n0 = texture(noise_t, tuv / vec2(39.0, 71.0)); vec4 n1 = texture(noise_t, tuv / vec2(9.0, 17.0)); vec4 n2 = texture(noise_t, tuv / 2.3);
	vec4 a = texture(fine_d, tuv / 2.6); vec4 b = texture(worn_d, tuv.yx / 5.2);
	vec3 na = texture(fine_n, tuv / 2.6).rgb; vec4 nb = texture(worn_n, tuv.yx / 5.2); nb.xy = nb.yx;
	float wear = smoothstep(0.38, 0.68, n0.g * 0.6 + n1.g * 0.45);
	float bl = clamp(wear * 0.65 + (b.a - 0.5) * 0.3, 0.0, 0.8);
	vec3 col = mix(a.rgb * vec3(1.75, 2.0, 2.05), b.rgb * vec3(0.60, 0.63, 0.64), bl);
	col *= mix(0.80, 1.18, n1.r * 0.5 + n2.r * 0.3 + n0.r * 0.2);
	vec3 nm = mix(na, nb.rgb, bl); float rough = mix(0.80, 0.90, bl) + (n2.r - 0.5) * 0.12;
	// polished tyre tracks and rubber laid through the bends
	float tr = 0.0; for (int i = 0; i < 2; i++) { float c = (i == 0 ? -1.0 : 1.0) * 2.25; tr += exp(-pow((x - c - 0.82) / 0.34, 2.0)) + exp(-pow((x - c + 0.82) / 0.34, 2.0)); }
	tr = min(tr, 1.0) * (0.55 + 0.45 * n1.g); col *= 1.0 - 0.17 * tr; rough -= 0.10 * tr;
	float turn = COLOR.b; float side = COLOR.a > 0.5 ? 1.0 : -1.0;
	float rub = exp(-pow((x - side * 1.5) / 1.35, 2.0)) * turn * (0.5 + 0.8 * n1.r); col *= 1.0 - 0.34 * rub; rough -= 0.08 * rub;
	// repair patches with sealed seams
	vec2 pc = vec2(floor((x + 4.6) / 3.07), floor(s / 11.0)); float ph = fract(sin(dot(pc, vec2(12.99, 78.23))) * 43758.5); vec2 pf = vec2(fract((x + 4.6) / 3.07) * 3.07, fract(s / 11.0) * 11.0);
	if (ph > 0.90 && ax < half_width - 0.1) { float e = min(min(pf.x - 0.25, 2.75 - pf.x), min(pf.y - 1.0, 6.0 + ph * 3.0 - pf.y)) + (n2.r - 0.5) * 0.05; float in_ = smoothstep(0.0, 0.02, e); col = mix(col, a.rgb * 1.55, in_ * 0.75); col *= 1.0 - 0.5 * smoothstep(0.05, 0.01, abs(e)); }
	// paint
	float chip = smoothstep(0.30, 0.52, n2.r * 0.55 + n1.r * 0.3 + b.a * 0.25);
	float edge = band(ax, half_width - 0.28, 0.065);
	float ds = fract(s / 9.0) * 9.0; float solid = smoothstep(0.35, 0.5, turn);
	float dash = smoothstep(0.0, 0.03, ds) * smoothstep(4.03, 4.0, ds);
	float centre = mix(band(x, 0.0, 0.06) * dash, band(ax, 0.11, 0.05), step(0.5, solid));
	float paint = max(edge, centre) * mix(0.55, 1.0, chip);
	float sl = min(s, track_len - s);
	if (sl < 0.62 && ax < half_width - 0.35) { vec2 q = floor(vec2(x / 0.31, (s < 50.0 ? s : s - track_len) / 0.31 + 20.0)); float chk = mod(q.x + q.y, 2.0); paint = max(paint, chk * mix(0.7, 1.0, chip)); col *= 0.55; }
	col = mix(col, vec3(0.66, 0.64, 0.58), paint * 0.88); nm = mix(nm, vec3(0.5, 0.5, 1.0), paint * 0.6); rough = mix(rough, 0.62, paint);
	// ragged tarmac edge into the gravel verge
	float hard = COLOR.r;
	float lim = half_width + 0.06 + (n2.r - 0.5) * 0.34 + (n1.r - 0.5) * 0.25;
	float vg = smoothstep(lim - 0.03, lim + 0.05, ax) * (1.0 - hard);
	vec4 g = texture(gravel_d, tuv / 2.2); vec3 gn = texture(gravel_n, tuv / 2.2).rgb;
	float dust = smoothstep(half_width - 0.55, half_width + 0.1, ax) * (1.0 - hard) * smoothstep(0.35, 0.65, n2.r * 0.6 + n1.g * 0.4);
	col = mix(col, g.rgb * vec3(0.45, 0.6, 0.7), dust * 0.55 * (1.0 - vg));
	vec3 vc = mix(g.rgb * vec3(0.66, 0.90, 1.10), g.rgb * vec3(0.42, 0.66, 0.56), smoothstep(0.4, 0.7, n1.g + (ax - half_width - 1.0) * 0.3)) * mix(0.75, 1.15, n2.r);
	col = mix(col, vc, vg); nm = mix(nm, gn, vg); rough = mix(rough, 0.95, vg);
	vec2 lm = texture(light_map, world_uv(wp)).rg; float tun = COLOR.g;
	ALBEDO = col; ROUGHNESS = clamp(rough, 0.3, 1.0); SPECULAR = mix(0.5, 0.25, vg);
	NORMAL_MAP = vec3(nm.xy, 1.0); NORMAL_MAP_DEPTH = 0.75;
	AO = mix(lm.g, 0.06, tun); v_vis = lm.r * (1.0 - tun); v_trans = 0.0;
	if (tun > 0.5) {   // light pools from the lamps every 10 m, baked analytically
		float z = abs(fract(s / 10.0 + 0.5) - 0.5) * 10.0; float pool = 1.0 / (1.0 + z * z * 0.16) * 0.8 + 0.18;
		EMISSION = ALBEDO * vec3(1.0, 0.63, 0.32) * pool * 2.1 * (1.0 - 0.35 * ax / half_width);
	}
}
