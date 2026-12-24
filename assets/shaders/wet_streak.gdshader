// File: res://assets/shaders/wet_streak.gdshader
// Wave 11 look3 (spec 14.10): the smeared reflection of a lamp head or a lit sign on a wet road. One quad per light
// (instance origin = the ground under the light, COLOR = its colour): from there toward whatever camera renders it, as a
// real reflection does, additive, broken up by the asphalt and the drops.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled, blend_add;

uniform float strength = 0.5;
uniform float reach = 130.0;

varying vec3 tint;
varying vec2 at;
varying float fade;

void vertex() {
	vec3 o = MODEL_MATRIX[3].xyz;
	vec2 to = CAMERA_POSITION_WORLD.xz - o.xz;
	float d = max(length(to), 0.01);
	vec2 dir = to / d;
	float l = clamp(d * 0.6, 2.0, 15.0);
	float w = 0.38 + d * 0.006;
	vec2 p = o.xz + dir * (UV.y * l - 0.4) + vec2(-dir.y, dir.x) * (UV.x - 0.5) * 2.0 * w;
	at = p;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(p.x, o.y, p.y, 1.0);
	tint = COLOR.rgb;
	fade = smoothstep(2.0, 9.0, d) * (1.0 - smoothstep(reach * 0.45, reach, d));
}

void fragment() {
	float across = 1.0 - abs(UV.x - 0.5) * 2.0;
	float along = smoothstep(0.0, 0.12, UV.y) * pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.3);
	float grain = 0.72 + 0.28 * sin(at.x * 9.0 + TIME * 5.0) * sin(at.y * 11.0 - TIME * 4.0);
	ALBEDO = tint * strength * fade * across * across * along * grain;
}
