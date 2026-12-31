shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
// Leaves and needles on the High trees: cut out of their picture, light comes
// through them, and they stir in the wind.

uniform sampler2D picture : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec3 tint : source_color = vec3(1.0);
uniform float cut = 0.42;
uniform float fuller = 0.25; // how much the crown is kept full far off

varying vec3 tree_at;

void vertex() {
	tree_at = MODEL_MATRIX[3].xyz;
	vec3 here = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float slow = sin(TIME * 0.9 + here.x * 0.35 + here.z * 0.27);
	float quick = sin(TIME * 3.1 + here.x * 2.3 + here.y * 1.7) * (1.0 - UV.y);
	VERTEX += vec3(slow * 0.012 * VERTEX.y, quick * 0.02, slow * 0.008 * VERTEX.y + quick * 0.012);
}

void fragment() {
	vec4 leaf = texture(picture, UV);
	// Far off, the small mipmaps thin the leaves out: keep the crown full.
	vec2 across = dFdx(UV) * 512.0;
	vec2 down = dFdy(UV) * 512.0;
	float level = 0.5 * log2(max(dot(across, across), dot(down, down)) + 0.0001);
	if (leaf.a * (1.0 + max(0.0, level) * fuller) < cut) {
		discard;
	}
	// No two trees quite the same green.
	float own = fract(sin(dot(floor(tree_at.xz * 4.0), vec2(12.9898, 78.233))) * 43758.5453);
	ALBEDO = leaf.rgb * tint * mix(vec3(0.86, 0.90, 0.85), vec3(1.16, 1.06, 0.92), own);
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = 0.6;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;  // lit like the crown they're part of, from either side
	ROUGHNESS = 0.62;
	SPECULAR = 0.3;
	BACKLIGHT = ALBEDO * vec3(0.55, 0.62, 0.30);
}
