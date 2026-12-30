shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_back;
// The characters on High: the same colours, lit like skin, cloth and metal.
// Takes the drawn shader's settings (toon.gdshader).

uniform sampler2D paint : source_color, filter_nearest, hint_default_white;
uniform sampler2D face : source_color, filter_linear_mipmap, hint_default_white;
uniform bool is_face = false;
uniform float shut = 0.0;
uniform float glow = 0.0;
uniform float most = 0.62;
uniform float around = 0.9;
uniform vec3 shade : source_color = vec3(0.60, 0.56, 0.74);

varying vec3 spot;

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1) * 17.0;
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
	spot = VERTEX;
}

void fragment() {
	vec3 tint = texture(paint, vec2(UV.x, 0.5)).rgb;
	float shine = UV.y;
	if (is_face) {
		tint = texture(face, vec2(UV.x + (shut > 0.5 ? 0.5 : 0.0), UV.y)).rgb;
		shine = 0.0;
	}
	float lamp = step(1.5, shine);
	shine *= 1.0 - lamp;
	// Skin is warm and not grey: light goes a little way into it.
	bool skin = is_face || (tint.r > tint.g && tint.g > tint.b && tint.r > 0.55 && tint.b > 0.25 && shine < 0.2);
	float weave = noise(spot * 420.0) * 0.6 + noise(spot * 90.0) * 0.4;
	ALBEDO = tint * mix(1.0, mix(0.82, 1.06, weave), skin ? 0.25 : 1.0);
	EMISSION = tint * max(glow, lamp);
	METALLIC = smoothstep(0.35, 0.7, shine) * 0.85;
	ROUGHNESS = skin ? 0.52 : mix(0.88, 0.30, clamp(shine, 0.0, 1.0));
	SPECULAR = skin ? 0.4 : 0.35;
	RIM = skin ? 0.12 : 0.25;
	RIM_TINT = 0.6;
	SSS_STRENGTH = skin ? 0.35 : 0.0;
}
