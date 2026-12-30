shader_type spatial;
render_mode cull_back;
#define OWN_LIGHT
#include "lit.gdshaderinc"
// Every opaque part of the car: paint with flake and clear coat, metal, rubber, leather and plastic.
global uniform vec4 car_light;   // sun visibility, sky openness, tunnel lamp level, dirt
uniform vec3 col : source_color = vec3(0.5);
uniform vec3 edge_col : source_color = vec3(0.0);
uniform float edge = 0.0;
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float spec = 0.5;
uniform float coat = 0.0;
uniform float flake = 0.0;
uniform float ao_amount = 1.0;
uniform float vertex_ao = 0.0;
uniform float dirt = 0.0;
uniform float inside = 0.0;
uniform float nd = 0.0;
uniform vec2 nscale = vec2(1.0);
uniform vec3 glow : source_color = vec3(0.0);
uniform float glow_e = 0.0;
uniform sampler2D nmap : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D flake_t : filter_linear_mipmap, repeat_enable;
uniform sampler2D ao_t : filter_linear_mipmap, hint_default_white;
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
varying vec3 op; varying vec3 on; varying float v_coat;
void vertex() { op = VERTEX; on = NORMAL; }
void fragment() {
	float ao = mix(1.0, mix(texture(ao_t, UV2).r, COLOR.r, vertex_ao), ao_amount); vec3 c = col; float r = rough;
	float fres = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 2.2); c = mix(c, edge_col, fres * edge);
	vec3 n = NORMAL;
	if (flake > 0.0) { vec3 f = texture(flake_t, op.xz * 9.0 + op.y * 7.0).xyz * 2.0 - 1.0; float fade = clamp(1.0 - length(fwidth(op)) * 260.0, 0.0, 1.0); c *= 1.0 + f.x * flake * fade * 1.4; vec3 ft = normalize(cross(n, vec3(0.03, 1.0, 0.05))); n = normalize(n + (ft * f.x + cross(n, ft) * f.y) * flake * 0.22 * fade); }
	float d = dirt * car_light.w * smoothstep(0.62, 0.12, op.y) * smoothstep(0.25, 0.75, texture(noise_t, op.zy * vec2(0.6, 0.9)).g + 0.25);
	c = mix(c, vec3(0.20, 0.155, 0.11), d * 0.75); r = mix(r, 0.9, d);
	ALBEDO = c; METALLIC = metal * (1.0 - d); ROUGHNESS = r; SPECULAR = spec; NORMAL = n;
	if (nd > 0.0) { NORMAL_MAP = texture(nmap, UV * nscale).xyz; NORMAL_MAP_DEPTH = nd; }
	if (metal > 0.9) { vec3 R = (INV_VIEW_MATRIX * vec4(reflect(-VIEW, NORMAL), 0.0)).xyz; ALBEDO *= mix(vec3(0.17, 0.16, 0.13), vec3(1.0), smoothstep(-0.10, 0.06, R.y + (texture(noise_t, R.xz * 0.7).r - 0.5) * 0.10)); }      // the road and hills block the lower sky
	v_coat = coat * (1.0 - d); CLEARCOAT = v_coat; CLEARCOAT_ROUGHNESS = 0.04;
	float sky = mix(car_light.y, car_light.y * 0.8, inside);
	AO = ao * mix(sky, 0.10, step(0.001, car_light.z)); AO_LIGHT_AFFECT = 0.25; v_vis = car_light.x; v_trans = 0.0;
	EMISSION = glow * glow_e + c * (1.0 - metal * 0.6) * vec3(1.0, 0.63, 0.32) * car_light.z * ao * (0.35 + 0.65 * max((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y, 0.0));
}
void light() {
	float vis = LIGHT_IS_DIRECTIONAL ? v_vis : 1.0; vec3 L = LIGHT_COLOR * ATTENUATION * vis; float nl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += L * nl / 3.14159; vec3 H = normalize(VIEW + LIGHT); float nh = max(dot(NORMAL, H), 0.0); float nv = max(dot(NORMAL, VIEW), 0.02); float a = max(ROUGHNESS * ROUGHNESS, 0.012);
	float k = a * 0.5; float g = 0.25 / ((nl * (1.0 - k) + k) * (nv * (1.0 - k) + k)); float s5 = pow(1.0 - max(dot(LIGHT, H), 0.0), 5.0);
	vec3 f0 = mix(vec3(0.08 * SPECULAR_AMOUNT), ALBEDO, METALLIC); SPECULAR_LIGHT += L * nl * min(ggx(nh, a) * g, 60.0) * (f0 + (1.0 - f0) * s5);
	if (v_coat > 0.0) { float cg = 0.25 / max(nl * nv, 0.06); SPECULAR_LIGHT += L * nl * min(ggx(nh, 0.012) * cg, 90.0) * (0.04 + 0.96 * s5) * v_coat; }
}
