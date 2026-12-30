shader_type spatial;
#include "lit.gdshaderinc"
uniform sampler2D alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nrm : filter_linear_mipmap, repeat_enable;
uniform float lo = 0.0;
uniform float hi = 10000.0;
uniform vec3 tint : source_color = vec3(1.0);
varying float vis0; varying float skyo;
void vertex() { vec3 o = MODEL_MATRIX[3].xyz; float d = distance(o, cam_pos) + (INSTANCE_CUSTOM.x - 0.5) * 14.0; if (d < lo || d >= hi) VERTEX = vec3(0.0); vec2 lm = textureLod(light_map, world_uv(o), 0.0).rg; vis0 = lm.r; skyo = lm.g; }
void fragment() { ALBEDO = texture(alb, UV).rgb * tint; ROUGHNESS = 0.92; SPECULAR = 0.2; NORMAL_MAP = vec3(texture(nrm, UV).xy, 1.0); AO = skyo * COLOR.r; v_vis = vis0; v_trans = 0.0; }
