shader_type sky;
render_mode use_half_res_pass;
// The sky on High: light scattered round the sun, soft clouds with lit edges,
// stars, and your moon. The same controls as the drawn one (DayNight).

uniform vec3 top : source_color = vec3(0.10, 0.38, 0.85);
uniform vec3 horizon : source_color = vec3(0.62, 0.86, 0.98);
uniform vec3 sea : source_color = vec3(0.10, 0.42, 0.66);
uniform vec3 cloud_light : source_color = vec3(1.0);
uniform vec3 cloud_shade : source_color = vec3(0.62, 0.74, 0.92);
uniform vec3 sun_colour : source_color = vec3(1.0, 0.95, 0.75);
uniform float cloud_cover = 1.0;
uniform float turn = 0.0;
uniform float night = 0.0;
uniform vec3 moon_way = vec3(0.0, 0.5, -0.8);
uniform float moon_size = 0.12;
uniform float moon_spin = 0.0;
uniform float moon_there = 1.0;

float spot(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 45758.5453);
}

// Your home moon, painted: dark seas, craters with a lit rim, and the dome
// your house stands under, a point of light that comes round. rgb, a: cover.
vec4 home_moon(vec3 eye) {
	vec3 way = normalize(moon_way);
	float close = dot(eye, way);
	if (close < cos(moon_size * 1.6)) {
		return vec4(0.0);
	}
	vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), way));
	vec3 rise = cross(way, side);
	vec2 at = vec2(dot(eye, side), dot(eye, rise)) / sin(moon_size);
	float far = length(at);
	float glow = pow(max(0.0, 1.0 - (far - 1.0) / 0.55), 2.0) * 0.3 * night;
	if (far > 1.0) {
		return vec4(0.75, 0.82, 1.0, glow);
	}
	vec3 ball = vec3(at, sqrt(1.0 - far * far));
	float a = moon_spin * TAU;
	vec3 p = ball;
	p.xy = mat2(vec2(0.97, 0.25), vec2(-0.25, 0.97)) * p.xy;
	p = vec3(p.x * cos(a) - p.z * sin(a), p.y, p.x * sin(a) + p.z * cos(a));
	vec3 c = vec3(0.93, 0.92, 0.88);
	float seas = sin(p.x * 3.1 + 1.0) * sin(p.y * 3.7 + p.z * 2.0) + 0.45 * sin(p.z * 6.0 + p.x * 4.0 + 2.0);
	c = mix(c, vec3(0.70, 0.72, 0.80), smoothstep(0.32, 0.38, seas));
	for (int k = 0; k < 14; k++) {  // craters spread evenly over the ball
		float y = 1.0 - (float(k) + 0.5) / 7.0;
		float r = sqrt(1.0 - y * y);
		vec3 middle = vec3(cos(float(k) * 2.4) * r, y, sin(float(k) * 2.4) * r);
		float wide = 0.10 + 0.17 * fract(float(k) * 0.618);
		float d = distance(p, middle) / wide;
		c = mix(c, vec3(1.0, 0.99, 0.95), smoothstep(1.25, 1.18, d));
		c = mix(c, vec3(0.62, 0.64, 0.74), smoothstep(1.02, 0.95, d));
		c = mix(c, vec3(0.76, 0.77, 0.83), smoothstep(0.80, 0.72, d));
	}
	float home = distance(p, normalize(vec3(0.35, 0.3, 0.9)));
	c = mix(c, vec3(0.55, 0.92, 1.0), smoothstep(0.085, 0.075, home));
	c = mix(c, vec3(1.0, 0.92, 0.62), smoothstep(0.045, 0.035, home));
	// Two flat tones, like the characters.
	float lit = smoothstep(-0.04, 0.02, dot(ball, normalize(vec3(-0.5, 0.45, 0.6))));
	c *= mix(vec3(0.50, 0.52, 0.74), vec3(1.0), lit);
	return vec4(c, smoothstep(1.0, 0.985, far));
}

float soft(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(spot(i), spot(i + vec2(1.0, 0.0)), f.x), mix(spot(i + vec2(0.0, 1.0)), spot(i + vec2(1.0, 1.0)), f.x), f.y);
}

float billow(vec2 p) {
	float sum = 0.0;
	float share = 0.5;
	for (int k = 0; k < 6; k++) {
		sum += soft(p) * share;
		p = mat2(vec2(1.6, 1.2), vec2(-1.2, 1.6)) * p + 3.1;
		share *= 0.5;
	}
	return sum;
}

void sky() {
	float up = EYEDIR.y;
	vec3 zenith = top * mix(vec3(0.55, 0.75, 1.0), vec3(1.0), night);
	vec3 c = mix(horizon * 0.85, zenith, 1.0 - exp(-max(up, 0.0) * 6.5));
	float close = LIGHT0_ENABLED ? dot(EYEDIR, LIGHT0_DIRECTION) : -1.0;
	float day = 1.0 - night;
	if (up > 0.0 && night > 0.01) {
		vec2 g = vec2(atan(EYEDIR.x, EYEDIR.z) / TAU * 340.0 * sqrt(max(0.02, 1.0 - up * up)), asin(up) * 95.0);
		vec2 cell = floor(g);
		float seed = spot(cell);
		vec2 at = vec2(spot(cell + 7.0), spot(cell + 13.0)) * 0.6 + 0.2;
		c += step(0.86, seed) * exp(-pow(length(fract(g) - at) * 14.0, 2.0)) * (0.4 + 2.0 * fract(seed * 91.0)) * night;
	}
	if (LIGHT0_ENABLED) {
		c += sun_colour * (pow(max(close, 0.0), 6.0) * 0.10 + pow(max(close, 0.0), 90.0) * 0.35) * (0.3 + 0.7 * day);
		if (!AT_CUBEMAP_PASS) {
			c += sun_colour * smoothstep(0.99985, 0.99994, close) * mix(1.5, 14.0, day);
		}
	}
	if (!AT_CUBEMAP_PASS && moon_there > 0.0) {
		vec4 home = home_moon(EYEDIR);
		c = mix(c, mix(mix(c, home.rgb, 0.45), home.rgb, night), home.a * moon_there);
	}
	if (up > 0.01) {
		vec2 p = EYEDIR.xz / (up + 0.12) * 1.15 + vec2(turn * 60.0, turn * 22.0);
		float thick = smoothstep(0.52, 0.74, billow(p) + (cloud_cover - 1.0) * 0.25);
		vec2 to_sun = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION.xz + vec2(0.001)) : vec2(1.0, 0.0);
		float behind = smoothstep(0.45, 0.85, billow(p + to_sun * 0.22));
		vec3 heap = mix(cloud_light * 1.15, cloud_shade * 0.8, behind * 0.85);
		heap += sun_colour * pow(max(close, 0.0), 12.0) * (1.0 - thick) * 0.8;  // the bright rim
		c = mix(c, heap, thick * smoothstep(0.01, 0.16, up) * 0.92);
	}
	COLOR = mix(sea * 0.7, c, smoothstep(-0.02, 0.01, up));
}
