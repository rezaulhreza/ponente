shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
#include "lit.gdshaderinc"
global uniform vec4 car_light;
uniform vec3 tint : source_color = vec3(0.012, 0.018, 0.02);
uniform float alpha = 0.62;
void fragment() {
	float f = 0.04 + 0.96 * pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 5.0); ALBEDO = tint; ROUGHNESS = 0.03; METALLIC = 0.0; SPECULAR = 0.6; ALPHA = clamp(alpha + f, 0.0, 1.0);
	AO = car_light.y; v_vis = car_light.x; v_trans = 0.0;
}
