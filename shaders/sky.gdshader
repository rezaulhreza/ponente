shader_type sky;
uniform sampler2D pano : filter_linear, repeat_enable, hint_default_black;
uniform vec3 sun = vec3(-0.95, 0.22, -0.2);
uniform vec2 pano_sun = vec2(38.5, 7.9);   // azimuth, elevation in the photograph (degrees)
uniform float energy = 1.0;
uniform float sat = 1.1;
void sky() {
	vec3 d = normalize(EYEDIR); float e = degrees(asin(clamp(d.y, -1.0, 1.0))); float se = degrees(asin(sun.y));
	// stretch elevation so the photographed sun sits exactly on the light direction
	float ee = e < se ? e * pano_sun.y / se : pano_sun.y + (e - se) * (90.0 - pano_sun.y) / (90.0 - se); ee = max(ee, 0.35);
	float az = degrees(atan(d.x, -d.z)) - degrees(atan(sun.x, -sun.z)) + pano_sun.x;
	vec3 c = textureLod(pano, vec2(az / 360.0 + 0.5, 0.5 - ee / 180.0), 0.0).rgb; c = min(c, vec3(14.0));
	c = mix(vec3(dot(c, vec3(0.3, 0.6, 0.1))), c, sat) * energy;
	float m = max(dot(d, normalize(sun)), 0.0); float low = exp(-max(e, 0.0) / 9.0);
	c += vec3(1.0, 0.56, 0.22) * (pow(m, 7.0) * 0.42 * low + pow(m, 60.0) * 0.75 + pow(m, 900.0) * 5.0) * energy;
	c = mix(c, vec3(1.0, 0.70, 0.46) * (0.55 + 0.75 * pow(m, 3.0)) * energy, low * 0.38);
	if (!AT_CUBEMAP_PASS) c += vec3(1.0, 0.86, 0.62) * smoothstep(0.99988, 0.99994, m) * 60.0;
	if (e < 0.0) c = mix(c, vec3(0.10, 0.11, 0.10) * energy, smoothstep(0.0, -14.0, e) * 0.85);
	COLOR = c;
}
