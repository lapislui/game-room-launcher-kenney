shader_type sky;
render_mode use_quarter_res_pass;
// A drawn sky: flat bands of blue, painted heaps of cloud (assets/sky/clouds.png,
// made by tools/paint/paint.py), a plain disc of sun or moon, stars at night.

uniform vec3 top : source_color = vec3(0.10, 0.38, 0.85);
uniform vec3 horizon : source_color = vec3(0.62, 0.86, 0.98);
uniform vec3 sea : source_color = vec3(0.10, 0.42, 0.66);
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.74, 0.92);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.95, 0.75);
uniform sampler2D clouds : filter_linear, repeat_enable;
uniform float cloud_cover = 1.0;
uniform float turn = 0.0;
uniform float night = 0.0;

float spot(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453);
}

void sky() {
	float up = EYEDIR.y;
	float t = clamp(up / 0.75, 0.0, 1.0);
	vec3 c = mix(horizon, top, pow(t, 0.62));
	float round_x = atan(EYEDIR.x, EYEDIR.z) / TAU;
	if (up > 0.0) {
		if (night > 0.01) {
			vec2 g = vec2(round_x * 220.0 * (1.0 - t * 0.6), asin(up) * 70.0);
			vec2 cell = floor(g);
			float seed = spot(cell);
			vec2 at = vec2(spot(cell + 7.0), spot(cell + 13.0)) * 0.6 + 0.2;
			float size = 0.05 + 0.09 * fract(seed * 91.0);
			c += step(0.9, seed) * (1.0 - smoothstep(size * 0.7, size, length(fract(g) - at))) * night * vec3(0.85, 0.9, 1.0);
		}
		if (LIGHT0_ENABLED) {
			float close = dot(EYEDIR, LIGHT0_DIRECTION);
			c = mix(c, sun_colour, smoothstep(0.985, 1.0, close) * 0.35);
			c = mix(c, sun_colour, smoothstep(0.9982, 0.9984, close));
		}
	}
	float high = asin(clamp(up, -1.0, 1.0)) / 1.05;
	if (high > 0.0 && high < 1.0) {
		vec4 heap = textureLod(clouds, vec2(round_x + turn, 1.0 - high), 0.0);
		c = mix(c, mix(cloud_shade, cloud_light, smoothstep(0.4, 1.0, heap.g)), heap.r * cloud_cover);
	}
	COLOR = mix(sea, c, smoothstep(-0.012, 0.0, up));
}
