shader_type spatial;
// Streaks of wind (or sand) winding up a funnel.
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

uniform vec4 colour : source_color = vec4(1.0);
uniform float thick = 0.5;
uniform float fade = 1.0;

void fragment() {
	float a = UV.x * TAU;
	float up = 1.0 - UV.y;
	float one = sin(a * 2.0 + up * 16.0 - TIME * 9.0);
	float two = sin(a * 3.0 + up * 31.0 - TIME * 14.0);
	float streak = smoothstep(0.1, 1.0, one * 0.65 + two * 0.45);
	ALBEDO = mix(colour.rgb, vec3(1.0), streak * 0.3);
	ALPHA = (streak * 0.75 + 0.14) * thick * smoothstep(0.0, 0.08, up) * (1.0 - smoothstep(0.7, 1.0, up)) * fade;
}
