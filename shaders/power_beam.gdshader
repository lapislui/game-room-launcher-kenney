shader_type spatial;
// A beam or a bolt of lightning: white-hot along the middle, coloured at the edge.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_never;

uniform vec4 colour : source_color = vec4(1.0);
uniform float heat = 1.0; // how white the middle is
uniform float fade = 1.0;

varying vec3 along; // which way the beam runs (from the vertex colour)

void vertex() {
	along = (MODELVIEW_MATRIX * vec4(COLOR.rgb * 2.0 - 1.0, 0.0)).xyz;
}

void fragment() {
	// How near the middle this is, even when you look right along the beam.
	vec3 axis = normalize(along);
	vec3 across = VIEW - axis * dot(VIEW, axis);
	float facing = clamp(dot(normalize(NORMAL), across / max(length(across), 0.001)), 0.0, 1.0);
	ALBEDO = mix(colour.rgb, vec3(1.0), smoothstep(0.55, 0.95, facing) * heat);
	ALPHA = clamp(facing * 1.5, 0.0, 1.0) * colour.a * fade;
}
