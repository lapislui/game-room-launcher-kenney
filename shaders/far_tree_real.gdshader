shader_type spatial;
render_mode world_vertex_coords, cull_disabled, diffuse_burley, specular_schlick_ggx;
// A far tree as a flat picture that turns to face you (Nature, tools:
// tests/tools/bake_far_trees.gd). The picture has a row for each tree and a
// column for each of four sides.

uniform sampler2D picture : source_color, filter_linear_mipmap, repeat_disable;
uniform float row = 0.0;
uniform float rows = 6.0;
uniform vec2 size = vec2(3.0, 6.0); // metres, of the whole cell

varying flat vec2 cell;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	vec3 to = CAMERA_POSITION_WORLD - at;
	float turn = atan(to.x, to.z);
	float own = atan(MODEL_MATRIX[2].x, MODEL_MATRIX[2].z);
	cell = vec2(mod(floor((turn - own) / TAU * 4.0 + 0.5), 4.0), row);
	float big = length(MODEL_MATRIX[1].xyz);
	vec3 side = vec3(cos(turn), 0.0, -sin(turn));
	vec3 ahead = vec3(sin(turn), 0.0, cos(turn));
	vec3 out_to = normalize(ahead * 0.6 + side * (UV.x - 0.5) * 1.8 + vec3(0.0, 0.55, 0.0)); // rounded, like a crown
	VERTEX = at + (side * (UV.x - 0.5) * size.x + vec3(0.0, 1.0 - UV.y, 0.0) * size.y) * big;
	NORMAL = out_to;
}

void fragment() {
	vec4 seen = texture(picture, (cell + clamp(UV, 0.01, 0.99)) / vec2(4.0, rows));
	if (seen.a < 0.4) {
		discard;
	}
	ALBEDO = seen.rgb;
	NORMAL = FRONT_FACING ? NORMAL : -NORMAL;
	ROUGHNESS = 0.8;
	SPECULAR = 0.2;
	BACKLIGHT = ALBEDO * vec3(0.4, 0.45, 0.2);
}
