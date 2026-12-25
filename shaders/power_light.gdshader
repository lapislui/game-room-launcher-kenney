shader_type spatial;
// What the Light Ring makes: see-through, its sides told apart by a light from
// above, bright where it turns away from you, with a slow shimmer running up.
render_mode unshaded, cull_back, shadows_disabled, depth_draw_always;

uniform vec4 colour : source_color = vec4(0.35, 1.0, 0.55, 1.0);

varying vec3 way;
varying vec3 spot;

void vertex() {
	way = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float top = dot(normalize(way), normalize(vec3(0.45, 0.8, 0.35))) * 0.5 + 0.5;
	float edge = pow(1.0 - abs(dot(normalize(NORMAL), normalize(VIEW))), 3.0);
	float run = smoothstep(0.92, 1.0, sin(spot.y * 5.0 - TIME * 6.0));
	ALBEDO = mix(colour.rgb * mix(0.22, 0.95, top), vec3(0.9, 1.0, 0.94), clamp(edge * 0.6 + run * 0.35, 0.0, 1.0));
	ALPHA = 0.78 + edge * 0.2;
}
