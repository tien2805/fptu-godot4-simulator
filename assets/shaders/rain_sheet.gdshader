// File: res://assets/shaders/rain_sheet.gdshader
// Wave 11 look3 (spec 14.10): the rain of RainNight. One mesh of streaks (VERTEX = a random point of the unit box, UV =
// the corner of the streak) wrapped round whatever camera renders it, so nothing follows the camera and no particle is
// simulated on the CPU. Thin and see-through, dense enough to read in a still: never a white curtain.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform vec3 box = vec3(22.0, 13.0, 22.0);
uniform vec3 fall = vec3(1.4, -17.0, 0.7);
uniform vec3 col : source_color = vec3(0.72, 0.78, 1.0);
uniform float alpha = 0.5;
uniform float len = 0.7;

varying float fade;

void vertex() {
	vec3 rel = fract(VERTEX + (fall * TIME - CAMERA_POSITION_WORLD) / box) - 0.5;
	vec3 at = rel * box;                                      // from the camera
	float d = length(at);
	vec3 axis = normalize(fall);
	vec3 side = normalize(cross(axis, at) + vec3(0.0001));
	float w = max(0.004, d * 0.0013);                         // about two pixels, whatever the distance
	vec3 wp = CAMERA_POSITION_WORLD + at + axis * (UV.y - 0.5) * len + side * (UV.x - 0.5) * 2.0 * w;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(wp, 1.0);
	VERTEX = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	fade = smoothstep(1.8, 4.0, d) * (1.0 - smoothstep(7.5, 11.0, d));
}

void fragment() {
	ALBEDO = col;
	ALPHA = alpha * fade * smoothstep(0.0, 0.35, UV.y) * (1.0 - smoothstep(0.7, 1.0, UV.y));
}
