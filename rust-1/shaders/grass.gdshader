shader_type spatial;
render_mode cull_disabled, shadows_disabled;
// Grass tufts: sway in the wind and shrink away in the distance.

uniform float fade_start = 38.0;
uniform float fade_end = 62.0;

varying vec3 blade_color;

void vertex() {
	vec3 origin = MODEL_MATRIX[3].xyz;
	float dist = distance(origin, CAMERA_POSITION_WORLD);
	float keep = 1.0 - smoothstep(fade_start, fade_end, dist);
	blade_color = COLOR.rgb;
	VERTEX.x += sin(TIME * 1.7 + origin.x * 0.6 + origin.z * 0.4) * 0.10 * VERTEX.y;
	VERTEX *= keep;
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = blade_color;
	NORMAL = normalize((VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * smoothstep(0.35, 0.45, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) { facing = ATTENUATION; }
	DIFFUSE_LIGHT += (0.55 * smoothstep(0.02, 0.05, facing) + 0.45 * smoothstep(0.50, 0.53, facing)) * LIGHT_COLOR / PI;
}
