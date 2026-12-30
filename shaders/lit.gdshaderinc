// Shared lighting: Lambert + GGX, multiplied by the baked long-range sun visibility.
global uniform vec3 cam_pos;
global uniform vec3 sun_dir;
uniform sampler2D light_map : filter_linear, repeat_disable;   // R sun visibility, G sky openness
varying float v_vis;
varying float v_trans;
vec2 world_uv(vec3 p) { return (p.xz + 1024.0) / 2048.0; }
float ggx(float nh, float a) { float a2 = a * a; float f = nh * nh * (a2 - 1.0) + 1.0; return a2 / (3.14159 * f * f); }
#ifndef OWN_LIGHT
void light() {
	float vis = LIGHT_IS_DIRECTIONAL ? v_vis : 1.0;
	vec3 L = LIGHT_COLOR * ATTENUATION * vis;
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += L * nl / 3.14159;
	if (v_trans > 0.0) {
		float wrap = max(dot(-NORMAL, LIGHT) * 0.5 + 0.5, 0.0);
		float fwd = pow(max(dot(VIEW, -LIGHT), 0.0), 5.0);
		DIFFUSE_LIGHT += L * v_trans * (wrap * 0.35 + fwd * 1.1) * vec3(1.0, 0.92, 0.55) / 3.14159;
	}
	vec3 H = normalize(VIEW + LIGHT);
	float a = max(ROUGHNESS * ROUGHNESS, 0.02);
	float nv = max(dot(NORMAL, VIEW), 0.02);
	float k = a * 0.5;
	float g = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k));
	float fr = 0.04 + 0.96 * pow(1.0 - max(dot(LIGHT, H), 0.0), 5.0);
	SPECULAR_LIGHT += L * nl * ggx(max(dot(NORMAL, H), 0.0), a) * g * fr * SPECULAR_AMOUNT;
}
#endif
