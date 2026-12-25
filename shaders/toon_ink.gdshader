shader_type spatial;
render_mode unshaded, cull_front, shadows_disabled;
// The ink line round a drawn character: its back faces, pushed out a little,
// about the same width on screen near and far.

uniform vec3 ink : source_color = vec3(0.035, 0.025, 0.035);
uniform float width = 0.0016;

void vertex() {
	float away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += NORMAL * width * clamp(away, 0.6, 5.0);
}

void fragment() {
	ALBEDO = ink;
}
