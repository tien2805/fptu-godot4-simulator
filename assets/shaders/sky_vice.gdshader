// File: res://assets/shaders/sky_vice.gdshader
// Wave 11 look3 (spec 14.9): the Xavalo City sky. Each look's top and horizon colours with a third band at the horizon,
// a big sun disc with a halo at dawn and sunset, a moon disc and hash stars at night (ViceStyle.SKY sets the uniforms).
// No TIME and no LIGHT* input, so the engine never re-renders the radiance map by itself; the disc, the stars and the
// moon's spots are left out of the radiance pass (AT_CUBEMAP_PASS), where they would only make reflections flicker.
shader_type sky;
render_mode use_debanding;

uniform vec3 top_col : source_color = vec3(0.18, 0.62, 0.95);
uniform vec3 horizon_col : source_color = vec3(0.78, 0.93, 0.96);
uniform vec3 band_col : source_color = vec3(1.0);
uniform float band_amount = 0.5;       // strength of the third band on the sun's side
uniform float band_far = 0.5;          // ... and its share on the other side
uniform float band_width = 9.0;        // larger = thinner
uniform vec3 ground_h : source_color = vec3(0.8);
uniform vec3 ground_b : source_color = vec3(0.3);
uniform float energy = 1.0;
uniform vec3 disc_dir = vec3(0.0, 0.5, -0.8);
uniform vec3 disc_col : source_color = vec3(1.0);
uniform vec3 disc_low : source_color = vec3(1.0);   // the lower edge of the disc (the low sun is redder)
uniform float disc_size = 0.02;        // radius in radians, 0 = none
uniform float disc_energy = 1.0;
uniform float halo = 0.0;
uniform float halo_tight = 60.0;
uniform bool moon = false;
uniform float stars = 0.0;
uniform float overcast : hint_range(0.0, 1.0) = 0.0;
uniform vec3 overcast_col : source_color = vec3(0.12, 0.09, 0.2);

float hash(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.x + p.y) * p.z);
}

void sky() {
	float y = EYEDIR.y;
	float c = 1.0 - acos(clamp(y, -1.0, 1.0)) / (PI * 0.5);   // 0 at the horizon, 1 at the zenith
	vec2 flat_sun = normalize(disc_dir.xz + vec2(0.0001));
	float side = 0.5 + 0.5 * dot(normalize(EYEDIR.xz + vec2(0.0001)), flat_sun);
	vec3 col;
	if (c >= 0.0) {
		col = mix(horizon_col, top_col, 1.0 - pow(1.0 - c, 3.2));
		float b = exp(-c * band_width) * band_amount * mix(band_far, 1.0, side * side);
		col = mix(col, band_col, clamp(b, 0.0, 1.0));
	} else {
		vec3 near = mix(ground_h, band_col, band_amount * mix(band_far, 1.0, side * side) * 0.6);
		col = mix(near, ground_b, 1.0 - pow(1.0 + c, 5.0));
	}
	float d = dot(EYEDIR, disc_dir);
	float clear = 1.0 - overcast;
	col += disc_col * halo * clear * (pow(max(d, 0.0), halo_tight) + 0.35 * pow(max(d, 0.0), halo_tight * 0.16));
	if (!AT_CUBEMAP_PASS) {
		if (stars > 0.0 && y > 0.0) {
			vec3 p = EYEDIR * 95.0;
			vec3 cell = floor(p);
			float h = hash(cell);
			if (h > 0.972) {
				vec3 at = cell + 0.3 + 0.4 * vec3(hash(cell + 7.1), hash(cell + 13.7), hash(cell + 29.3));
				at = normalize(at) * 95.0;                                   // on the sphere: a round dot
				float bright = 0.35 + 0.65 * hash(cell + 3.3);
				float s = 1.0 - smoothstep(0.03, 0.10 + 0.07 * bright, distance(p, at));
				col += vec3(0.85, 0.9, 1.0) * s * bright * stars * clear * smoothstep(0.02, 0.3, y);
			}
		}
		if (disc_size > 0.0) {
			float ang = acos(clamp(d, -1.0, 1.0));
			float inside = (1.0 - smoothstep(disc_size * 0.94, disc_size * 1.04, ang)) * smoothstep(-0.012, 0.004, y);
			vec3 disc = mix(disc_low, disc_col, smoothstep(-0.9, 0.5, (y - disc_dir.y) / disc_size));
			if (moon) {
				vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), disc_dir));
				vec3 up = cross(disc_dir, right);
				vec2 q = vec2(dot(EYEDIR, right), dot(EYEDIR, up)) / disc_size;
				float spots = (1.0 - smoothstep(0.2, 0.36, distance(q, vec2(-0.35, 0.3)))) + (1.0 - smoothstep(0.12, 0.26, distance(q, vec2(0.2, 0.42))))
					+ (1.0 - smoothstep(0.16, 0.3, distance(q, vec2(0.12, -0.1)))) + (1.0 - smoothstep(0.08, 0.2, distance(q, vec2(-0.3, -0.42))));
				disc *= 1.0 - 0.22 * min(spots, 1.0) - 0.12 * dot(q, q);
			}
			col = mix(col, disc * disc_energy, inside * clear);
		}
	}
	col = mix(col, overcast_col * mix(1.0, 0.65, clamp(c * 2.0, 0.0, 1.0)), overcast * 0.9);
	COLOR = col * energy;
}
