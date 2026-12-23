shader_type spatial;
// A Kenney building with walk-in rooms: its painted window glass (the texels
// in glass_uv) turns see-through below glass_top (world height, the room's
// ceiling), so you see into the room from the street and out from inside.
// Drawn both sides: from inside you see the walls' backs. With cull_disabled
// Godot already flips NORMAL for back faces before fragment() runs, so they're
// lit the right way without flipping it again here.
render_mode cull_disabled, depth_prepass_alpha;

uniform sampler2D albedo_tex : source_color, filter_nearest;
uniform vec4 glass_uv = vec4(0.5, 0.25, 0.75, 0.5); // u0, v0, u1, v1
uniform float glass_top = 3.0;
uniform vec3 tint : source_color = vec3(0.04, 0.06, 0.09);

varying float world_y;

void vertex() {
	world_y = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
}

void fragment() {
	vec3 colour = texture(albedo_tex, UV).rgb;
	bool glass = UV.x >= glass_uv.x && UV.x <= glass_uv.z && UV.y >= glass_uv.y && UV.y <= glass_uv.w && world_y < glass_top;
	if (glass) {
		ALBEDO = mix(colour, tint, 0.45);
		ALPHA = 0.14;
		ROUGHNESS = 0.05;
		SPECULAR = 0.9;
	} else {
		ALBEDO = colour;
		ALPHA = 1.0;
		ROUGHNESS = 0.8;
	}
}
