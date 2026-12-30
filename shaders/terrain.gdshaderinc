#include "lit.gdshaderinc"
uniform sampler2D splat : filter_linear_mipmap, repeat_disable;     // rock, forest, sand, gravel
uniform sampler2D tnormal : filter_linear_mipmap, repeat_disable;   // nx, nz, ao, canopy/hole
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D grass_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D turf_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D forest_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_n : filter_linear_mipmap, repeat_enable;
uniform sampler2D rock2_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_d : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D gravel_n : filter_linear_mipmap, repeat_enable;
uniform bool far = false;
varying vec3 wp;
varying vec3 wn;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = NORMAL; }
void fragment() {
	vec2 uv = world_uv(wp);
	float dist = length(wp - cam_pos);
	vec3 N = normalize(wn);
	vec4 sp; vec4 tn; vec2 lm;
	vec4 n0 = texture(noise_t, wp.xz / 310.0); vec4 n1 = texture(noise_t, wp.xz / 47.0); vec4 n2 = texture(noise_t, wp.xz / 6.3);
	if (far) {
		float sl = 1.0 - N.y;
		float r = smoothstep(0.17, 0.34, sl + (n0.g - 0.5) * 0.35 + (n1.r - 0.5) * 0.12);
		float f = smoothstep(0.42, 0.56, texture(noise_t, wp.xz / 1900.0).g * 0.5 + n0.g * 0.5) * (1.0 - r);
		sp = vec4(r, f, smoothstep(5.0, 1.0, wp.y + n1.r * 3.0) * (1.0 - r), 0.0); tn = vec4(0.5, 0.5, 1.0, 1.0 - f * 0.6); lm = vec2(1.0, 0.85);
	} else {
		sp = texture(splat, uv); tn = texture(tnormal, uv); lm = texture(light_map, uv).rg;
#ifdef HOLES
		if (texture(tnormal, uv, -8.0).a < 0.22) discard;
#endif
		vec2 nxz = tn.xy * 2.0 - 1.0; N = normalize(vec3(nxz.x, sqrt(max(1.0 - dot(nxz, nxz), 0.01)), nxz.y));
	}
	float near = 1.0 - smoothstep(60.0, 260.0, dist);
	// base grassland: straw to olive, driven by broad noise
	float green = smoothstep(0.30, 0.66, n0.r * 0.30 + n0.g * 0.35 + n1.g * 0.25 + n2.r * 0.12);
	vec4 g0 = texture(grass_d, wp.xz / 2.7); vec4 g1 = texture(turf_d, wp.xz / 3.9);
	vec3 straw = g0.rgb * vec3(0.60, 0.74, 0.56); vec3 turf = g1.rgb * vec3(1.25, 1.95, 2.4);
	float gh = clamp(green * 1.5 - 0.25 + (g1.a - g0.a) * 0.8, 0.0, 1.0);
	vec3 col = mix(straw, turf, gh);
	float h = mix(g0.a, g1.a, gh);
	vec3 nm = texture(grass_n, wp.xz / 2.7).rgb; float rough = 0.95; float spec = 0.25;
	col *= mix(0.58, 1.34, n1.r * 0.5 + n2.r * 0.5);
	float w;
	if (sp.g > 0.01) {
		vec4 c = texture(forest_d, wp.xz / 3.1); w = smoothstep(0.3, 0.7, sp.g + (c.a - h) * 0.45);
		col = mix(col, c.rgb * vec3(0.70, 0.76, 0.62), w); h = mix(h, c.a, w); nm = mix(nm, texture(forest_n, wp.xz / 3.1).rgb, w);
	}
	if (sp.b > 0.01) { vec4 c = texture(sand_d, wp.xz / 4.0); w = smoothstep(0.3, 0.7, sp.b + (c.a - h) * 0.3); col = mix(col, c.rgb * vec3(1.05, 0.98, 0.85), w); h = mix(h, c.a, w); }
	if (sp.a > 0.01) {
		vec4 c = texture(gravel_d, wp.xz / 2.2); w = smoothstep(0.35, 0.65, sp.a + (c.a - h) * 0.4 + (n2.r - 0.5) * 0.5);
		col = mix(col, c.rgb * vec3(0.68, 0.94, 1.15), w); h = mix(h, c.a, w); nm = mix(nm, texture(gravel_n, wp.xz / 2.2).rgb, w);
	}
	vec2 dn = (nm.xy * 2.0 - 1.0) * near;
	vec3 Nd = normalize(N + vec3(dn.x, 0.0, -dn.y) * 0.9);
	if (sp.r > 0.01) {
		vec3 b = pow(abs(N), vec3(5.0)); b /= b.x + b.y + b.z;
		float s1 = 1.0 / 7.5;
		b = max(b - 0.06, 0.0); b /= b.x + b.y + b.z; vec2 ux = wp.zy * vec2(s1, -s1); vec2 uz = wp.xy * vec2(s1, -s1); vec2 uy = wp.xz * s1; vec4 cx = vec4(0.0); vec4 cy = vec4(0.0); vec4 cz = vec4(0.0); vec3 rx = vec3(0.0); vec3 rz = vec3(0.0);
		vec2 xa = dFdx(ux); vec2 xb = dFdy(ux); vec2 za = dFdx(uz); vec2 zb = dFdy(uz); vec2 ya = dFdx(uy); vec2 yb = dFdy(uy);
		if (b.x > 0.0) { cx = textureGrad(rock_d, ux, xa, xb); rx = textureGrad(rock_n, ux, xa, xb).rgb * 2.0 - 1.0; }
		if (b.z > 0.0) { cz = textureGrad(rock_d, uz, za, zb); rz = textureGrad(rock_n, uz, za, zb).rgb * 2.0 - 1.0; }
		if (b.y > 0.0) cy = textureGrad(rock2_d, uy, ya, yb);
		vec4 c = cx * b.x + cz * b.z + cy * b.y;
		float lay = texture(noise_t, vec2(wp.y / 17.0 + n1.g * 0.35, 0.31)).r;
		c.rgb *= mix(vec3(0.62, 0.72, 0.82), vec3(1.10, 1.36, 1.62), lay * 0.65 + n1.r * 0.35);
		if (dist > 90.0) { float s2 = 1.0 / 31.0; vec3 m = texture(rock_d, wp.zy * vec2(s2, -s2)).rgb * b.x + texture(rock_d, wp.xy * vec2(s2, -s2)).rgb * b.z + c.rgb * b.y; c.rgb = mix(c.rgb, m * 1.05, smoothstep(90.0, 300.0, dist) * 0.65); }
		w = smoothstep(0.32, 0.62, sp.r + (c.a - h) * 0.45);
		float ns = 0.35 + 0.65 * near;
		vec3 Nr = normalize(N + (vec3(0.0, rx.y, rx.x) * b.x + vec3(rz.x, rz.y, 0.0) * b.z) * 1.15 * ns);
		col = mix(col, c.rgb, w); Nd = normalize(mix(Nd, Nr, w)); rough = mix(rough, 0.86, w); spec = mix(spec, 0.4, w);
	}
	// wet band above the waterline
	float wet = smoothstep(2.4, 0.2, wp.y + (n1.r - 0.5) * 1.5); col *= mix(1.0, 0.42, wet); rough = mix(rough, 0.35, wet);
	col *= mix(1.0, tn.a, 0.5);
	ALBEDO = col; ROUGHNESS = rough; SPECULAR = spec;
	NORMAL = normalize((VIEW_MATRIX * vec4(Nd, 0.0)).xyz);
	AO = tn.b * lm.g; v_vis = lm.r * mix(1.0, tn.a, smoothstep(140.0, 260.0, dist)); v_trans = 0.0;
}
