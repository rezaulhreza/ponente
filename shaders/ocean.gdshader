shader_type spatial;
render_mode cull_back, specular_schlick_ggx;
uniform sampler2D waves : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sea : filter_linear, repeat_disable;     // terrain height around the coast
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
global uniform vec3 cam_pos;
global uniform vec3 sun_dir;
varying vec3 wp;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
vec2 wn(vec2 p, float s, vec2 v) { return texture(waves, p / s + v * TIME / s).rg * 2.0 - 1.0; }
void fragment() {
	float d = length(wp - cam_pos); vec2 p = wp.xz;
	float f1 = exp(-d / 160.0); float f2 = exp(-d / 900.0);
	vec2 n = wn(p, 23.0, vec2(1.1, 0.5)) * 0.5 * f1 + wn(p.yx, 71.0, vec2(-0.9, 1.3)) * 0.55 * mix(0.25, 1.0, f2) + wn(p, 310.0, vec2(2.2, 1.0)) * 0.55 * mix(0.45, 1.0, f2);
	float gust = texture(noise_t, p / 900.0 + TIME * 0.002).g; n *= mix(0.55, 1.15, gust);
	vec3 N = normalize(vec3(n.x, 1.7, n.y));
	vec2 suv = (p + 1024.0) / 2048.0; float inb = step(0.002, suv.x) * step(suv.x, 0.998) * step(0.002, suv.y) * step(suv.y, 0.998);
	float depth = mix(30.0, -(texture(sea, suv).r * 63.75 - 30.0), inb);
	vec3 V = normalize(cam_pos - wp);
	vec3 deep = vec3(0.004, 0.032, 0.052); vec3 mid = vec3(0.010, 0.095, 0.115); vec3 shal = vec3(0.075, 0.27, 0.24);
	vec3 col = mix(shal, mid, smoothstep(0.3, 5.0, depth)); col = mix(col, deep, smoothstep(4.0, 17.0, depth));
	// thin crests glow when the low sun is behind them
	float sss = pow(max(dot(V, -sun_dir), 0.0), 3.0) * clamp(n.x * 0.8 + 0.3, 0.0, 1.0); col += vec3(0.02, 0.10, 0.08) * sss * f2;
	float fn = texture(noise_t, p / 9.0 + TIME * 0.012).r * 0.55 + texture(noise_t, p / 31.0 - TIME * 0.008).r * 0.5; float swell = sin(depth * 2.1 + TIME * 0.7 + fn * 5.0) * 0.5 + 0.5;
	float foam = smoothstep(2.6, 0.1, depth) * smoothstep(0.42, 0.62, fn + swell * 0.22) + smoothstep(0.55, 0.05, depth) * 0.6;
	float cap = smoothstep(0.62, 0.72, texture(noise_t, p / 57.0 + TIME * 0.015).r * 0.5 + texture(noise_t, p / 13.0).r * 0.5) * f2 * 0.35; foam = clamp(foam + cap * smoothstep(0.5, 0.8, gust), 0.0, 1.0);
	ALBEDO = mix(col, vec3(0.80, 0.82, 0.80), foam); ROUGHNESS = mix(mix(0.13, 0.30, 1.0 - f2), 0.9, foam); SPECULAR = 0.5; METALLIC = 0.0;
	NORMAL = normalize((VIEW_MATRIX * vec4(N, 0.0)).xyz);
}
