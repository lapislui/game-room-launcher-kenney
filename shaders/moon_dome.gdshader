shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// The air dome: next to nothing face on, a pale blue line at the edges, and
// thin ribs.

void fragment() {
	float edge = pow(1.0 - abs(dot(NORMAL, VIEW)), 3.0);
	vec2 grid = abs(fract(UV * vec2(16.0, 8.0) - 0.5) - 0.5) / fwidth(UV * vec2(16.0, 8.0));
	float rib = 1.0 - min(min(grid.x, grid.y) / 1.6, 1.0);
	ALBEDO = vec3(0.55, 0.8, 1.0);
	ALPHA = clamp(edge * 0.16 + rib * 0.22 + 0.01, 0.0, 0.4);
}
