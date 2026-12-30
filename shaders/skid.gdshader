shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled;
#include "lit.gdshaderinc"
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
varying vec3 wp;
void vertex() { wp = VERTEX; }
void fragment() {
	float n = texture(noise_t, UV * vec2(0.9, 0.12)).r; float e = smoothstep(0.0, 0.16, UV.x) * smoothstep(1.0, 0.84, UV.x); vec2 lm = texture(light_map, world_uv(wp)).rg;
	ALBEDO = COLOR.rgb; ROUGHNESS = 0.7; SPECULAR = 0.35; AO = lm.g; v_vis = lm.r; v_trans = 0.0; ALPHA = COLOR.a * e * mix(0.55, 1.0, n);
}
