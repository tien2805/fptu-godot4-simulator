// File: res://assets/shaders/skyline_ring.gdshader
// Wave 11 look3 (spec 14.11): the far city round the horizon (SkylineRing). A cylinder of 2 500 m radius round whatever
// camera renders it, pushed to the far plane: every real building stands in front of it. Unshaded, tinted with the look's
// fog colour. skyline_ring.png: R = the far row, G = the near row, B = lit windows (night only).
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D skyline : repeat_enable, filter_linear_mipmap;
uniform vec3 far_col : source_color = vec3(0.8);
uniform vec3 near_col : source_color = vec3(0.7);
uniform vec3 dot_col : source_color = vec3(1.0, 0.8, 0.5);
uniform float alpha = 0.8;
uniform float dots = 0.0;

void vertex() {
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000002;
}

void fragment() {
	vec4 t = texture(skyline, vec2(UV.x * 3.0, UV.y));
	float n = smoothstep(0.4, 0.6, t.g);
	float f = smoothstep(0.4, 0.6, t.r);
	float lit = t.b * dots * max(n, f);
	ALBEDO = mix(far_col, near_col, n) + dot_col * lit;
	ALPHA = clamp(max(n, f * 0.75) * alpha + lit * 0.6, 0.0, 1.0);
}
