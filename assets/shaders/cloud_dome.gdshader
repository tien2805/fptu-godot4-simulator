// File: res://assets/shaders/cloud_dome.gdshader
// Wave 11 look3 (spec 14.9): the cloud dome of SkyDome. A unit sphere drawn round whatever camera renders it, at the far
// plane and before every other transparent thing (render_priority), so it needs no node that follows the camera. Unshaded
// and fog-free. sky_clouds.png: R = the banks (each bank its own strength: `cover` keeps the strong ones), G = the light
// on them, B = the high streaks. Two slow scrolls.
shader_type spatial;
render_mode unshaded, fog_disabled, cull_disabled, depth_draw_never, shadows_disabled, blend_mix;

uniform sampler2D clouds : repeat_enable, filter_linear_mipmap;
uniform vec3 lit_col : source_color = vec3(1.0);
uniform vec3 under_col : source_color = vec3(0.8);
uniform float alpha = 0.9;
uniform float cover : hint_range(0.0, 1.0) = 0.4;
uniform float streaks : hint_range(0.0, 1.0) = 0.5;
uniform float speed = 0.0011;

varying vec3 dir;

void vertex() {
	dir = VERTEX;
	POSITION = PROJECTION_MATRIX * vec4(mat3(VIEW_MATRIX) * VERTEX, 1.0);
	POSITION.z = POSITION.w * 0.0000001;   // reversed Z: just in front of the sky
}

void fragment() {
	vec3 d = normalize(dir);
	float el = asin(clamp(d.y, -1.0, 1.0)) / (PI * 0.5);
	vec2 uv = vec2(atan(d.x, d.z) / TAU * 3.0 + TIME * speed, 1.0 - clamp(el / 0.52, 0.0, 1.0));
	vec4 t = textureGrad(clouds, uv, vec2(dFdx(d.x) + dFdx(d.z), 0.0) * 0.45, vec2(0.0, dFdy(el) * 1.92));   // no seam at the atan jump
	float thr = 1.0 - cover;
	float a = smoothstep(thr, thr + 0.16, t.r) * smoothstep(0.0, 0.035, el) * (1.0 - smoothstep(0.44, 0.52, el));
	vec2 hi = d.xz / (max(d.y, 0.0) + 0.22);
	float st = textureLod(clouds, hi * vec2(0.16, 0.42) + vec2(TIME * speed * 0.6, 0.0), 0.0).b * streaks * smoothstep(0.1, 0.35, el);
	vec3 col = mix(under_col, lit_col, t.g);
	col = mix(mix(lit_col, under_col, 0.3), col, clamp(a * 4.0, 0.0, 1.0));
	ALBEDO = col;
	ALPHA = clamp(max(a, st * 0.55) * alpha, 0.0, 1.0);
}
