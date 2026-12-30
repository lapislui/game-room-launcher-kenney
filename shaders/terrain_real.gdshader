shader_type spatial;
// The island's ground on High: the photographed grass, sand and rock with
// their relief, blended softly, and wet sand at the waterline.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float sea_level = -1.6;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

// The same picture at two sizes and turns, so its repeats don't show.
vec3 twice(sampler2D picture, vec2 at, float patch) {
	return mix(texture(picture, at).rgb, texture(picture, mat2(vec2(0.8, 0.6), vec2(-0.6, 0.8)) * at * 0.37).rgb, patch);
}

void fragment() {
	vec2 xz = world_pos.xz;
	float broad = texture(grass_albedo, xz / 97.0).g * 0.6 + texture(grass_albedo, xz / 31.0).g * 0.4;
	float patch = smoothstep(0.15, 0.55, broad);
	float high = world_pos.y - sea_level;
	float sand_w = 1.0 - smoothstep(0.75, 1.35, high + (broad - 0.35) * 0.8);
	float rock_w = 1.0 - smoothstep(0.70, 0.84, world_normal.y + (broad - 0.35) * 0.2);
	vec3 grass = twice(grass_albedo, xz / 2.4, patch * 0.6) * mix(vec3(0.36, 0.72, 0.36), vec3(0.52, 0.92, 0.46), patch);  // the photo is dry grass
	vec3 sand = twice(sand_albedo, xz / 3.0, 0.4) * vec3(1.12, 1.06, 0.96);
	vec3 rock = twice(rock_albedo, xz / 5.0, 0.4);
	vec3 bump = mix(mix(twice(grass_normal, xz / 2.4, patch * 0.6), twice(sand_normal, xz / 3.0, 0.4), sand_w), twice(rock_normal, xz / 5.0, 0.4), rock_w) * 2.0 - 1.0;
	float wet = 1.0 - smoothstep(0.12, 0.40, high);
	ALBEDO = mix(mix(grass, sand, sand_w), rock, rock_w) * mix(1.0, 0.5, wet);
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(world_normal + vec3(bump.x, 0.0, -bump.y) * mix(0.9, 0.15, wet)), 0.0)).xyz);
	ROUGHNESS = mix(mix(0.95, 0.8, rock_w), 0.18, wet);
	SPECULAR = 0.35;
}
