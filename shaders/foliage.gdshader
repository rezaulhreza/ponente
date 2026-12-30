shader_type spatial;
render_mode cull_disabled, diffuse_lambert, depth_draw_opaque;
#include "lit.gdshaderinc"
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_disable;
uniform float lo = 0.0;
uniform float hi = 10000.0;
uniform float sway = 1.0;
uniform float ground_blend = 0.0;
uniform vec3 tint_a : source_color = vec3(1.0);
uniform vec3 tint_b : source_color = vec3(1.0);
uniform float trans = 0.8;
uniform float sat = 0.75;
varying vec3 tint;
varying float vis0;
varying float skyo;
varying float cd;
void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz; float r = INSTANCE_CUSTOM.x; cd = distance(o, cam_pos);
	float d = cd + (r - 0.5) * 14.0;
	if (d < lo || d >= hi) { VERTEX = vec3(0.0); }
	else {
		float t = TIME * 1.1 + o.x * 0.05 + o.z * 0.07; vec3 w = vec3(sin(t) + 0.4 * sin(t * 2.7 + VERTEX.y), 0.0, cos(t * 0.8) + 0.4 * cos(t * 3.1 + VERTEX.x));
		VERTEX += w * COLOR.g * COLOR.g * 0.11 * sway;
		if (hi < 5000.0) VERTEX *= smoothstep(hi + 7.0, hi - 12.0, d) * step(5.0, ground_blend) + step(ground_blend, 5.0);
	}
	vec2 lm = textureLod(light_map, world_uv(o), 0.0).rg; vis0 = lm.r; skyo = lm.g; tint = mix(tint_a, tint_b, fract(r * 7.31 + COLOR.b * 0.35));
}
void fragment() {
	vec4 c = texture(alb, UV); vec2 sz = vec2(textureSize(alb, 0)); vec2 dx = dFdx(UV) * sz; vec2 dy = dFdy(UV) * sz; float mip = max(0.0, 0.5 * log2(max(dot(dx, dx), dot(dy, dy))));
	ALPHA = clamp(c.a * (1.0 + mip * 0.20), 0.0, 1.0); ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALBEDO = mix(vec3(dot(c.rgb, vec3(0.3, 0.6, 0.1))), c.rgb, sat) * tint * mix(0.72, 1.15, COLOR.r); ROUGHNESS = 0.72; SPECULAR = 0.22;
	if (!FRONT_FACING) NORMAL = -NORMAL;
	vec3 n = texture(nrm, UV).rgb * 2.0 - 1.0; NORMAL = normalize(NORMAL + (TANGENT * n.x + BINORMAL * n.y) * 0.38);
	AO = mix(0.45, 1.0, COLOR.r) * skyo; AO_LIGHT_AFFECT = 0.35; v_vis = vis0; v_trans = trans * mix(0.5, 1.25, COLOR.r);
}
