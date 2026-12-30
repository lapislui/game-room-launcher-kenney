shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
// Rain on the streets, over whatever they're made of: the ground darkens, then
// puddles spread from the low spots, with the sky in them and rings where
// drops land. Drawn: flat colours and clean edges.

uniform float wet = 0.0; // 0 dry, 1 soaked
uniform float raining = 0.0;
uniform vec3 sky : source_color = vec3(0.6, 0.7, 0.85);

varying vec3 spot;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 xz = spot.xz;
	float low = noise(xz * 0.42) * 0.65 + noise(xz * 1.3) * 0.35;
	float depth = low - (1.0 - wet * 0.42);
	float pool = smoothstep(0.0, 0.015, depth) * step(0.02, wet);
	float rim = pool * (1.0 - smoothstep(0.015, 0.035, depth));
	// One ring at a time in each half-metre square.
	vec2 cell = floor(xz * 2.0);
	float beat = TIME * 1.4 + hash(cell) * 7.0;
	vec2 drop = vec2(hash(cell + floor(beat)), hash(cell + floor(beat) + 9.0)) * 0.5 + 0.25;
	float out_to = fract(beat) * 0.3;
	float ring = (1.0 - smoothstep(0.0, 0.035, abs(distance(fract(xz * 2.0), drop) - out_to))) * (1.0 - fract(beat)) * raining;
	float flat_on = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.0);
	vec3 water = sky * mix(0.42, 0.95, flat_on) + ring * 0.35 + rim * 0.18;
	ALBEDO = mix(vec3(0.05, 0.05, 0.10), water, pool);
	ALPHA = mix(wet * 0.32, mix(0.62, 0.9, flat_on), pool);
}
