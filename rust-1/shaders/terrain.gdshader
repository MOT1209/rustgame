shader_type spatial;
// Island ground: biome colour from the vertices, painted in flat patches,
// with crisp sand, rock and road edges worked out per pixel.
render_mode cull_back;

uniform float road_radius = 68.0;
uniform float road_wobble = 6.0;
uniform float road_half_width = 3.4;

varying vec3 base_color;
varying float sandy;
varying vec3 world_pos;
varying vec3 world_normal;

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

float patches(vec2 p) {
	return value_noise(p) * 0.6 + value_noise(p * 2.7 + 11.0) * 0.4;
}

void vertex() {
	base_color = COLOR.rgb;
	sandy = COLOR.a;
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec2 p = world_pos.xz;
	float n = patches(p * 0.16);
	vec3 col = base_color * (0.84 + 0.09 * floor(n * 4.0));

	// Beach: dry sand, then a darker wet strip at the water line.
	float shore = world_pos.y + (patches(p * 0.35) - 0.5) * 0.9;
	if (shore < 1.35 && sandy > 0.5) {
		col = vec3(0.90, 0.79, 0.55) * (0.93 + 0.07 * floor(n * 3.0));
	}
	if (shore < 0.32) {
		col = mix(vec3(0.30, 0.27, 0.20), vec3(0.74, 0.62, 0.42), step(0.5, sandy));
	}
	// Bare rock on steep ground.
	float snowy = step(0.8, base_color.b);
	if (normalize(world_normal).y < 0.80 - 0.18 * snowy + (n - 0.5) * 0.08 && world_pos.y > 1.6) {
		col = vec3(0.47, 0.45, 0.47) * (0.85 + 0.12 * floor(n * 4.0));
	}
	// The ring road.
	float a = atan(p.y, p.x);
	float off = length(p) - (road_radius + road_wobble * sin(a * 3.0));
	float edge = abs(off) + (patches(p * 0.9) - 0.5) * 0.9;
	if (edge < road_half_width + 0.7) {
		col = vec3(0.52, 0.44, 0.34);
	}
	if (edge < road_half_width) {
		col = vec3(0.30, 0.30, 0.33) * (0.92 + 0.10 * floor(n * 3.0));
		if (abs(off) < 0.16 && fract(a * road_radius / 5.0) < 0.55) {
			col = vec3(0.86, 0.76, 0.42);
		}
	}
	ALBEDO = col;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * smoothstep(0.35, 0.45, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) {
		facing = max(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0) * ATTENUATION;
	}
	float band = 0.45 * smoothstep(0.02, 0.05, facing) + 0.30 * smoothstep(0.42, 0.45, facing)
			+ 0.25 * smoothstep(0.72, 0.75, facing);
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
