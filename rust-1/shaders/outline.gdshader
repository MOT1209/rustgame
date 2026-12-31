shader_type spatial;
// Ink outline: the back faces, pushed out along the averaged normals that
// MeshBuilder stores in CUSTOM0 (hard edges would tear the line open).
render_mode unshaded, cull_front, shadows_disabled;

uniform float width = 0.02;
uniform vec4 ink : source_color = vec4(0.07, 0.06, 0.09, 1.0);

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += CUSTOM0.xyz * width * clamp(dist * 0.12, 0.4, 2.2);
}

void fragment() {
	ALBEDO = ink.rgb;
}
