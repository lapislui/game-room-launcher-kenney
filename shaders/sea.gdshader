shader_type spatial;
render_mode cull_disabled, unshaded, fog_disabled;
// The sea, drawn: flat blue, a lighter band further off, and thin white
// ripples that open and close. No transparency (cheap).

uniform vec3 deep_color : source_color = vec3(0.05, 0.36, 0.62);
uniform vec3 shallow_color : source_color = vec3(0.14, 0.56, 0.76);
uniform vec3 foam : source_color = vec3(0.86, 0.96, 1.0);
uniform sampler2D ripples : filter_linear_mipmap, repeat_enable;
uniform float time_scale = 0.03;
// Set by DayNight: the time of day, and the colour far off, which the sky carries on with.
uniform vec3 light : source_color = vec3(1.0);
uniform vec3 far_colour : source_color = vec3(0.14, 0.50, 0.72);
uniform float far_from = 60.0;
uniform float far_to = 160.0;

void fragment() {
	vec3 world = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 uv = world.xz / 34.0;
	float a = texture(ripples, uv + vec2(TIME, TIME * 0.6) * time_scale * 0.5).r;
	float b = texture(ripples, uv * 1.7 - vec2(TIME * 0.8, -TIME * 0.3) * time_scale * 0.5).r;
	float wave = (a + b) * 0.5;
	float away = length(VERTEX);
	vec3 c = mix(deep_color, shallow_color, smoothstep(0.50, 0.52, wave) * 0.45 + smoothstep(60.0, 240.0, away) * 0.4);
	float line = 1.0 - smoothstep(0.004, 0.009, abs(wave - 0.60));
	c = mix(c, foam, line * (1.0 - smoothstep(40.0, 150.0, away)) * 0.8) * light;
	ALBEDO = mix(c, far_colour, smoothstep(far_from, far_to, away));
}
