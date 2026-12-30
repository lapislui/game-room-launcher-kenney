shader_type spatial;
render_mode cull_disabled, depth_draw_always, specular_schlick_ggx;
// The sea on High: small waves that catch the sky and the sun, clear in the
// shallows, dark where it's deep, with foam along the shore.

uniform vec3 light : source_color = vec3(1.0);
uniform vec3 far_colour : source_color = vec3(0.14, 0.50, 0.72);
uniform float far_from = 60.0;
uniform float far_to = 160.0;
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_picture : hint_depth_texture, filter_nearest, repeat_disable;

float swell(vec2 at) {
	return texture(ripples, at / 23.0 + vec2(TIME * 0.012, TIME * 0.007)).r * 0.55
		+ texture(ripples, at.yx / 9.0 - vec2(TIME * 0.022, TIME * 0.009)).r * 0.30
		+ texture(ripples, at / 3.1 + vec2(-TIME * 0.05, TIME * 0.04)).r * 0.15;
}

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float away = length(VERTEX);
	float step_by = 0.12 + away * 0.004;
	float here = swell(world.xz);
	vec2 slope = vec2(swell(world.xz + vec2(step_by, 0.0)) - here, swell(world.xz + vec2(0.0, step_by)) - here) / step_by;
	vec3 up = normalize(vec3(-slope.x, 1.0 / mix(0.9, 0.25, smoothstep(10.0, 180.0, away)), -slope.y));
	NORMAL = normalize((VIEW_MATRIX * vec4(up, 0.0)).xyz) * (FRONT_FACING ? 1.0 : -1.0);
	float depth = texture(depth_picture, SCREEN_UV).r;
#if CURRENT_RENDERER == RENDERER_COMPATIBILITY
	depth = depth * 2.0 - 1.0;
#endif
	vec4 floor_at = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, depth, 1.0);
	float deep = max(0.0, length(floor_at.xyz / floor_at.w) - away);
	float murk = 1.0 - exp(-deep * 0.35);
	float foam = (1.0 - smoothstep(0.0, 0.55, deep)) * smoothstep(0.42, 0.56, here + sin(TIME * 0.7 + deep * 5.0) * 0.06);
	vec3 water = mix(vec3(0.06, 0.26, 0.28), vec3(0.008, 0.045, 0.085), murk);
	ALBEDO = mix(mix(water, vec3(0.9), foam), far_colour * 0.4, smoothstep(far_from, far_to, away) * 0.6);
	ROUGHNESS = mix(0.06, 0.7, foam);
	SPECULAR = 0.5;
	ALPHA = clamp(max(1.0 - exp(-deep * 1.1), foam), 0.0, 1.0);
}
