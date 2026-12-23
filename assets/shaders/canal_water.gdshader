// File: res://assets/shaders/canal_water.gdshader
// Wave 11 look3 (spec 14.11): the canal and the ponds of the map: city_canal_water.png drifting slowly (two layers, so the
// tile never shows as one sliding picture). gloss 1 = the smooth, slightly metallic surface the material had before
// (classic); ViceStyle sets it to 0, as it makes every other opaque material matte: a mirror of the pale sky washes the
// canal out at low angles.
shader_type spatial;
render_mode cull_disabled;

uniform sampler2D water : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform vec3 tint : source_color = vec3(0.95, 0.985, 1.0);
uniform float gloss = 1.0;
uniform vec2 drift = vec2(0.010, 0.004);     // tiles per second

void fragment() {
	vec3 a = texture(water, UV + drift * TIME).rgb;
	vec3 b = texture(water, UV * 0.73 + vec2(0.37, 0.11) - drift.yx * 0.8 * TIME).rgb;
	ALBEDO = mix(a, b, 0.4) * tint;
	METALLIC = 0.3 * gloss;
	ROUGHNESS = mix(0.9, 0.15, gloss);
	SPECULAR = 0.5 * gloss;
}
