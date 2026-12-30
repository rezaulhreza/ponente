shader_type spatial;
render_mode unshaded, skip_vertex_transform, blend_mix, depth_draw_never, shadows_disabled;
// Soft darkness on the road under the car. The sun shadow is separate; this is the sky light the body blocks.
uniform vec2 half_size = vec2(0.92, 2.15);
uniform float strength = 0.86;
varying vec2 q;
void vertex() {
	q = VERTEX.xz; vec3 v = (MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz; float d = length(v);
	VERTEX = v * (1.0 - min(0.14, d * 0.2) / d); NORMAL = vec3(0.0, 1.0, 0.0);      // pulled towards the eye so bumps in the road never cut it
}
void fragment() {
	vec2 d = abs(q) - half_size + 0.35; float s = length(max(d, 0.0)) + min(max(d.x, d.y), 0.0) - 0.35;
	ALBEDO = vec3(0.006, 0.007, 0.010); ALPHA = strength * smoothstep(0.34, -0.42, s); 
}
