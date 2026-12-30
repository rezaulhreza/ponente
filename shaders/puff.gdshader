shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
global uniform vec4 car_light;
uniform sampler2D sheet : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_t : hint_depth_texture, filter_nearest;
varying flat vec4 cust;
void vertex() {
	cust = INSTANCE_CUSTOM; float s = length(MODEL_MATRIX[0].xyz); float c = cos(cust.x); float q = sin(cust.x); vec2 v = mat2(vec2(c, q), vec2(-q, c)) * VERTEX.xy * s;
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(INV_VIEW_MATRIX[0], INV_VIEW_MATRIX[1], INV_VIEW_MATRIX[2], MODEL_MATRIX[3]); VERTEX = vec3(v, 0.0);
	float k = floor(cust.y * 3.99); UV = (UV + vec2(mod(k, 2.0), floor(k / 2.0))) * 0.5;
}
void fragment() {
	vec4 t = texture(sheet, UV); float z = texture(depth_t, SCREEN_UV).r; vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, z, 1.0); float gap = -p.z / p.w + VERTEX.z; float near = smoothstep(0.3, 1.4, -VERTEX.z);
	vec3 lit = vec3(0.50, 0.56, 0.66) * mix(0.25, 1.0, car_light.y) * (1.0 - min(car_light.z, 1.0)) + vec3(1.35, 0.98, 0.66) * car_light.x * t.r + vec3(0.8, 0.5, 0.26) * car_light.z;
	ALBEDO = COLOR.rgb * lit * mix(0.75, 1.0, t.r); ALPHA = t.a * COLOR.a * clamp(gap * 2.2 + 0.05, 0.0, 1.0) * near;
}
