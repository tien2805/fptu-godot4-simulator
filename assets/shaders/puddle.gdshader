// File: res://assets/shaders/puddle.gdshader
// Wave 11 look3 (spec 14.10): a puddle at the kerb (the SwordDuel recipe: dark, see-through, mirror smooth) with the rings
// of the rain. puddle.png: the alpha of one blob.
shader_type spatial;
render_mode cull_back, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D blob : repeat_disable, filter_linear_mipmap;
uniform vec3 col : source_color = vec3(0.055, 0.06, 0.1);
uniform vec3 sky : source_color = vec3(0.62, 0.60, 0.95);   // the night sky it mirrors at a low angle
uniform float alpha = 0.8;
uniform float reach = 90.0;

varying vec3 wp;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float d = length(VERTEX);
	vec2 g = wp.xz * 2.2;
	vec2 cell = floor(g);
	float t = TIME * 1.3 + hash(cell) * 7.0;
	vec2 c = vec2(hash(cell + floor(t)), hash(cell + floor(t) + 17.0)) * 0.6 + 0.2;
	vec2 to = fract(g) - c;
	float r = length(to);
	float age = fract(t);
	float ring = sin((r - age * 0.45) * 42.0) * (1.0 - smoothstep(0.0, 0.12, abs(r - age * 0.4))) * (1.0 - age) * (1.0 - smoothstep(12.0, 25.0, d));
	vec3 n = normalize(vec3(to / max(r, 0.01) * ring * 0.45, 1.0).xzy);
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float graze = pow(1.0 - clamp(dot(normalize(VIEW), NORMAL), 0.0, 1.0), 3.0);
	ALBEDO = col;
	float rim = 1.0 - smoothstep(0.55, 0.98, textureLod(blob, UV, 3.0).a);          // a paler edge, so it reads on dark asphalt
	EMISSION = sky * (mix(0.12, 0.62, graze) + rim * 0.22);
	METALLIC = 0.3;
	ROUGHNESS = 0.05;
	SPECULAR = 1.0;
	ALPHA = texture(blob, UV).a * alpha * (1.0 - smoothstep(reach * 0.7, reach, d));
}
