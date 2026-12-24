shader_type spatial;
// A pool of lava on a flat square: crust drifting on bright rock, ragged edge.
render_mode unshaded, cull_disabled, shadows_disabled;

uniform float fade = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x), mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float flow = noise(p * 4.0 + vec2(TIME * 0.25, TIME * 0.15)) * 0.65 + noise(p * 9.0 - vec2(TIME * 0.3)) * 0.35;
	float out_from = length(p) + (noise(p * 5.0) - 0.5) * 0.28;
	float crust = smoothstep(0.5, 0.64, flow + out_from * 0.18);
	vec3 hot = mix(vec3(1.0, 0.82, 0.25), vec3(1.0, 0.32, 0.03), smoothstep(0.25, 0.55, flow));
	ALBEDO = mix(hot, vec3(0.16, 0.05, 0.03), max(crust, smoothstep(0.78, 0.9, out_from)));
	ALPHA = (1.0 - smoothstep(0.86, 0.92, out_from)) * fade;
}
