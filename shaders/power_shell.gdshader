shader_type spatial;
// A shell of energy (shields, domes, blasts): clear in the middle, bright at
// the rim, with honeycomb cells if asked.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 colour : source_color = vec4(1.0);
uniform float body = 0.08;
uniform float rim = 0.9;
uniform float cells = 0.0;
uniform vec2 cell_count = vec2(18.0, 10.0);
uniform float fade = 1.0;

float cell_edge(vec2 p) {
	vec2 r = vec2(1.0, 1.732);
	vec2 a = mod(p, r) - r * 0.5;
	vec2 b = mod(p - r * 0.5, r) - r * 0.5;
	vec2 g = abs(dot(a, a) < dot(b, b) ? a : b);
	return smoothstep(0.42, 0.5, max(dot(g, normalize(r)), g.x));
}

void fragment() {
	float facing = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float edge = pow(1.0 - facing, 2.5);
	float comb = cell_edge(UV * cell_count) * cells * (0.6 + 0.4 * sin(TIME * 3.0 + UV.y * 20.0));
	ALBEDO = mix(colour.rgb, vec3(1.0), edge * 0.35);
	ALPHA = clamp(body + edge * rim + comb * 0.45, 0.0, 1.0) * fade;
}
