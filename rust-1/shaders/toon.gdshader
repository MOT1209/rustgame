shader_type spatial;
// Stepped "tone" shading: the light falls in flat bands instead of a smooth
// gradient. Colours come from the vertices (see scripts/art/mesh_builder.gd).
// The Compatibility renderer with linear tonemapping shades in sRGB, so the
// colours are used exactly as they are written.
render_mode cull_back;

uniform vec4 tint : source_color = vec4(1.0);
uniform vec4 glow : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float glow_energy = 0.0;

varying vec3 base_color;

void vertex() {
	base_color = COLOR.rgb;
}

void fragment() {
	ALBEDO = base_color * tint.rgb;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
	EMISSION = glow.rgb * glow_energy;
}

void light() {
	float facing = dot(NORMAL, LIGHT) * smoothstep(0.35, 0.45, ATTENUATION);
	if (!LIGHT_IS_DIRECTIONAL) {
		facing = max(dot(NORMAL, LIGHT) * 0.5 + 0.5, 0.0) * ATTENUATION;
	}
	float band = 0.55 * smoothstep(0.02, 0.05, facing) + 0.45 * smoothstep(0.50, 0.53, facing);
	DIFFUSE_LIGHT += band * LIGHT_COLOR / PI;
}
