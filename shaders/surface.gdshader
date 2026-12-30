shader_type spatial;
render_mode cull_back;
#include "lit.gdshaderinc"
// Masonry, concrete, plaster and scanned rock: one textured surface with grime and baked light.
uniform sampler2D alb : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D nrm : filter_linear_mipmap_anisotropic, repeat_enable;   // xy, roughness, ao
uniform sampler2D noise_t : filter_linear_mipmap, repeat_enable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float scale = 0.4;
uniform float nd = 1.0;
uniform bool mesh_uv = false;
uniform float tunnel = 0.0;
uniform float grime = 0.35;
varying vec3 wp; varying vec3 wn; varying vec2 lm;
void vertex() { wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; wn = normalize(mat3(MODEL_MATRIX) * NORMAL); lm = textureLod(light_map, world_uv(wp + wn * 1.3), 0.0).rg; }
void fragment() {
	vec2 uv = mesh_uv ? UV : UV * scale; vec4 c = texture(alb, uv); vec4 n = texture(nrm, uv);
	float g = texture(noise_t, vec2(wp.x + wp.z, wp.y) / 5.7).g; float g2 = texture(noise_t, vec2(wp.x - wp.z, wp.y * 0.25) / 2.1).r;
	ALBEDO = c.rgb * tint * mix(1.0, mix(0.55, 1.15, g * 0.6 + g2 * 0.4), grime); ROUGHNESS = clamp(n.b, 0.25, 1.0); SPECULAR = 0.35;
	NORMAL_MAP = vec3(n.xy, 1.0); NORMAL_MAP_DEPTH = nd;
	AO = n.a * mix(clamp(lm.g + 0.15, 0.0, 1.0), 0.06, tunnel); v_vis = mix(clamp(lm.r + 0.0, 0.0, 1.0), 0.0, tunnel); v_trans = 0.0;
	if (tunnel > 0.5) {   // light pools from the lamps every 10 m, baked analytically
		float z = abs(fract(UV.x / 10.0 + 0.5) - 0.5) * 10.0; float pool = 1.0 / (1.0 + z * z * 0.16) * 0.8 + 0.18;
		EMISSION = ALBEDO * vec3(1.0, 0.63, 0.32) * pool * 1.5;
	}
}
