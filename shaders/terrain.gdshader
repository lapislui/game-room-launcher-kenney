shader_type spatial;
render_mode diffuse_toon, specular_disabled;
// Island ground, drawn: sand near the sea, rock on steep slopes, grass
// elsewhere, with clean edges between them. The pictures are painted by
// tools/paint/paint.py and mapped from above in world space.

uniform sampler2D grass_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D rock_albedo : source_color, filter_linear_mipmap, repeat_enable;
uniform float grass_tile = 5.0;
uniform float sand_tile = 5.0;
uniform float rock_tile = 7.0;
uniform float sea_level = -1.6;
uniform vec3 grass_tint : source_color = vec3(0.40, 0.70, 0.40);

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 xz = world_pos.xz;
	vec3 grass = texture(grass_albedo, xz / grass_tile).rgb;
	// Big flat patches of lighter and darker grass so the tiling doesn't show.
	float patch = texture(grass_albedo, xz / 83.0).g;
	float ragged = (patch - 0.55) * 0.9;
	grass *= mix(0.90, 1.08, smoothstep(0.5, 0.56, patch)) * grass_tint * 1.4;
	vec3 sand = texture(sand_albedo, xz / sand_tile).rgb * vec3(1.75, 1.72, 1.6);
	vec3 rock = texture(rock_albedo, xz / rock_tile).rgb * vec3(1.1, 1.2, 1.5);
	float sand_w = 1.0 - smoothstep(0.88, 0.94, world_pos.y - sea_level + ragged);
	float rock_w = 1.0 - smoothstep(0.73, 0.76, world_normal.y + ragged * 0.3);
	vec3 color = mix(mix(grass, sand, sand_w), rock, rock_w);
	// Wet, darker sand right at the waterline.
	float wet = 1.0 - smoothstep(0.24, 0.28, world_pos.y - sea_level + ragged * 0.4);
	ALBEDO = color * mix(1.0, 0.72, wet);
	ROUGHNESS = 0.2;
}
