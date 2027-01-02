shader_type sky;
// Painted sky: colour bands from the horizon up, long flat clouds, stars.
render_mode use_debanding;

uniform float daylight = 1.0;
uniform float dusk = 0.0;
uniform float cloud_shift = 0.0;
uniform float grey = 0.0;  // 1 = the sky is covered

float hash(vec2 p) {
	p = fract(p * vec2(123.34, 345.45));
	p += dot(p, p + 34.345);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
			mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void sky() {
	vec3 d = EYEDIR;
	float h = clamp(d.y, 0.0, 1.0);
	float step_h = floor(pow(h, 0.6) * 9.0) / 9.0;
	float t = mix(step_h, pow(h, 0.6), 0.55);

	vec3 day = mix(vec3(0.95, 0.90, 0.74), vec3(0.52, 0.79, 0.88), smoothstep(0.0, 0.26, t));
	day = mix(day, vec3(0.20, 0.54, 0.82), smoothstep(0.30, 0.95, t));
	vec3 night = mix(vec3(0.15, 0.24, 0.36), vec3(0.03, 0.06, 0.15), smoothstep(0.0, 0.6, t));
	vec3 sunset = mix(vec3(0.98, 0.58, 0.32), vec3(0.42, 0.35, 0.60), smoothstep(0.05, 0.7, t));
	vec3 col = mix(night, day, daylight);
	col = mix(col, sunset, dusk * 0.75);

	// Stars.
	if (daylight < 0.6 && d.y > 0.03) {
		vec2 cell = floor(d.xz / (d.y + 0.6) * 260.0);
		float s = hash(cell);
		if (s > 0.9975) { col += vec3(0.8) * (1.0 - daylight / 0.6) * fract(s * 913.0); }
	}

	if (LIGHT0_ENABLED) {
		float sun = dot(d, LIGHT0_DIRECTION);
		if (sun > 0.9991) { col = mix(vec3(0.95, 0.96, 0.90), vec3(1.0, 0.97, 0.80), daylight); }
		else if (sun > 0.9975) { col = mix(col, vec3(1.0, 0.95, 0.78), 0.45 * max(daylight, 0.2)); }
	}

	// Clouds: stretched blobs cut into two flat tones.
	if (d.y > 0.0) {
		vec2 uv = d.xz / (d.y + 0.22) * vec2(1.1, 2.3) + vec2(cloud_shift, 0.0);
		float n = value_noise(uv) * 0.62 + value_noise(uv * 2.3 + 7.0) * 0.28 + value_noise(uv * 5.1) * 0.10;
		float fade = smoothstep(0.02, 0.14, d.y);
		vec3 lit = mix(vec3(0.16, 0.20, 0.30), vec3(0.98, 0.98, 0.94), daylight);
		lit = mix(lit, vec3(1.0, 0.74, 0.55), dusk * 0.7);
		lit *= 1.0 - 0.35 * grey;
		if (n > 0.66) { col = mix(col, lit, 0.90 * fade); }
		else if (n > 0.55) { col = mix(col, lit, 0.38 * fade); }
	}
	vec3 cover = mix(vec3(0.66, 0.71, 0.75), vec3(0.44, 0.50, 0.56), smoothstep(0.0, 0.7, t)) * max(daylight, 0.12);
	COLOR = mix(col, cover, grey * 0.82);
}
