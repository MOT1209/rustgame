shader_type spatial;
// Cartoon sea: flat depth bands and moving foam. The depth comes from a small
// height map of the island, so no depth buffer is needed (cheap on phones).
render_mode unshaded, cull_disabled, shadows_disabled;

uniform sampler2D height_map : filter_linear, repeat_disable;
uniform float map_size = 360.0;
uniform float map_low = -6.0;
uniform float map_high = 4.0;
uniform float daylight = 1.0;

varying vec3 world_pos;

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

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 p = world_pos.xz;
	vec2 uv = p / map_size + 0.5;
	float ground = map_low;
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		ground = mix(map_low, map_high, texture(height_map, uv).r);
	}
	float depth = -ground;
	float wave = value_noise(p * 0.22 + vec2(TIME * 0.25, TIME * 0.16));
	float wobble = depth + (wave - 0.5) * 0.7;

	vec3 col = vec3(0.10, 0.40, 0.60);
	if (wobble < 4.6) { col = vec3(0.13, 0.50, 0.68); }
	if (wobble < 2.6) { col = vec3(0.22, 0.64, 0.75); }
	if (wobble < 1.2) { col = vec3(0.42, 0.79, 0.80); }

	// Foam: one line at the shore and one that rolls in.
	float roll = fract(TIME * 0.10) * 1.1;
	if (depth < 0.16 + wave * 0.16) { col = vec3(0.96, 0.98, 0.96); }
	else if (abs(depth - (1.2 - roll)) < 0.05 && wave > 0.35) { col = vec3(0.90, 0.97, 0.96); }
	// Sun glints on open water.
	float streak = value_noise(vec2(p.x * 0.10 + TIME * 0.12, p.y * 0.55));
	if (depth > 1.4 && streak > 0.80) { col = mix(col, vec3(0.80, 0.93, 0.95), 0.45); }

	ALBEDO = col * mix(vec3(0.16, 0.20, 0.30), vec3(1.0), daylight);
	ALPHA = clamp(0.62 + depth * 0.14, 0.62, 1.0);
}
