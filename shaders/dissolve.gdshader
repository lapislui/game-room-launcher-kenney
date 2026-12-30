shader_type spatial;
render_mode diffuse_toon, specular_disabled, cull_disabled;
// Something beaten burning away: holes open up through it, with a bright edge.

uniform vec4 paint : source_color = vec4(1.0);
uniform sampler2D picture : source_color, filter_linear_mipmap, hint_default_white;
uniform bool vertex_paint = false;
uniform vec3 edge : source_color = vec3(1.0, 0.6, 0.3);
uniform float glow = 0.0; // of its own colour, for things that shone
uniform float gone : hint_range(0.0, 1.0) = 0.0;
uniform float grain = 5.0; // holes to a metre

varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

void vertex() {
	spot = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float here = noise(spot * grain) * 0.7 + noise(spot * grain * 2.7) * 0.3;
	float left = here - (gone * 1.1 - 0.05);
	if (left < 0.0) {
		discard;
	}
	vec3 tint = paint.rgb * texture(picture, UV).rgb * (vertex_paint ? COLOR.rgb : vec3(1.0));
	ALBEDO = tint;
	ROUGHNESS = 0.07;
	EMISSION = tint * glow + edge * 2.2 * (1.0 - step(0.07, left)) * step(0.001, gone);
}
