shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Ink lines from the depth picture. A flat surface changes evenly from pixel
// to pixel (in 1 / distance), so any bend in that is an edge: the outside of
// a thing, or a corner on it.

uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 ink : source_color = vec3(0.07, 0.05, 0.10);
uniform float strength = 0.85;
uniform float thickness = 1.0; // of a line, in pixels at 900 lines high
uniform float fade_from = 45.0;
uniform float fade_to = 160.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

// 1 / distance at a point on screen.
float near_at(vec2 uv, mat4 unproject) {
	float depth = texture(depth_picture, uv).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 view = unproject * vec4(0.0, 0.0, depth, 1.0);
	return -view.w / view.z;
}

void fragment() {
	vec2 px = max(1.0, round(VIEWPORT_SIZE.y / 900.0)) * thickness / VIEWPORT_SIZE;
	float here = near_at(SCREEN_UV, INV_PROJECTION_MATRIX);
	float left = near_at(SCREEN_UV - vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float right = near_at(SCREEN_UV + vec2(px.x, 0.0), INV_PROJECTION_MATRIX);
	float up = near_at(SCREEN_UV - vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float down = near_at(SCREEN_UV + vec2(0.0, px.y), INV_PROJECTION_MATRIX);
	float away = 1.0 / max(here, 0.0001);
	// The bend, as a share of the distance. Positive: this side is in front.
	float bend = max(here * 2.0 - left - right, here * 2.0 - up - down) * away;
	float slope = max(abs(left - right), abs(up - down)) * away;
	float outline = smoothstep(0.035, 0.07, bend - slope * 0.12);
	// Corners on one thing bend far less, and only show close by.
	float corner = smoothstep(0.0022, 0.005, bend) * (1.0 - smoothstep(6.0, 16.0, away)) * 0.6;
	ALBEDO = ink;
	ALPHA = max(outline, corner) * strength * (1.0 - smoothstep(fade_from, fade_to, away));
}
