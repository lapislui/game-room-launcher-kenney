shader_type sky;
// The moon's sky: black, stars, and the island's blue planet, turning, where
// the gaming chair's window looks.

uniform vec3 planet_way = vec3(-0.86, 0.5, -0.11);
uniform float planet_size = 0.2;  // radians across, half
uniform float spin = 0.0;  // turns

float hash(vec3 p) {
	p = fract(p * vec3(443.897, 441.423, 437.195));
	p += dot(p, p.yzx + 19.19);
	return fract((p.x + p.y) * p.z);
}

float noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

vec3 stars(vec3 way, float cells, float rare) {
	vec3 at = way * cells;
	vec3 cell = floor(at);
	float pick = hash(cell);
	if (pick < rare) {
		return vec3(0.0);
	}
	vec3 spot = cell + 0.3 + 0.4 * vec3(hash(cell + 3.1), hash(cell + 5.7), hash(cell + 9.2));
	float dot_size = 1.0 - smoothstep(0.05, 0.24, distance(at, spot));
	return mix(vec3(0.7, 0.82, 1.0), vec3(1.0, 0.88, 0.7), hash(cell + 1.3)) * dot_size * (0.4 + hash(cell + 7.7));
}

// The ball turned on a leaning axis.
vec3 turned(vec3 p, float turns) {
	p.xy = mat2(vec2(0.94, 0.34), vec2(-0.34, 0.94)) * p.xy;
	float a = turns * TAU;
	return vec3(p.x * cos(a) - p.z * sin(a), p.y, p.x * sin(a) + p.z * cos(a));
}

void sky() {
	vec3 colour = vec3(0.004, 0.005, 0.013);
	if (AT_CUBEMAP_PASS) {
		COLOR = colour;  // nothing is lit by the sky
	} else {
	float band = noise(EYEDIR * 3.0 + 4.0) * smoothstep(0.45, 0.0, abs(dot(EYEDIR, normalize(vec3(0.5, 0.6, -0.4)))));
	colour += vec3(0.1, 0.07, 0.2) * band;
	colour += stars(EYEDIR, 60.0, 0.95) * 2.2 + stars(EYEDIR, 110.0, 0.93) * 1.1;
	vec3 way = normalize(planet_way);
	float away = acos(clamp(dot(EYEDIR, way), -1.0, 1.0));
	float edge = away / planet_size;
	if (edge < 1.0) {
		// A ball: the point on its near side, then sea, land, cloud and shade.
		vec3 side = normalize(cross(vec3(0.0, 1.0, 0.0), way));
		vec3 up = cross(way, side);
		vec2 flat_at = vec2(dot(EYEDIR, side), dot(EYEDIR, up)) / sin(planet_size);
		vec3 ball = vec3(flat_at, sqrt(max(0.0, 1.0 - dot(flat_at, flat_at))));
		vec3 globe = turned(ball, spin);
		float land = noise(globe * 2.6 + 11.0) * 0.65 + noise(globe * 7.0) * 0.35;
		vec3 ground = mix(vec3(0.04, 0.2, 0.5), vec3(0.18, 0.45, 0.16), smoothstep(0.53, 0.57, land));
		ground = mix(ground, vec3(0.72, 0.62, 0.36), smoothstep(0.525, 0.54, land) * smoothstep(0.575, 0.555, land));  // beaches
		ground = mix(ground, vec3(0.93, 0.96, 1.0), smoothstep(0.86, 0.9, abs(globe.y)));  // ice
		vec3 air = turned(ball, spin * 1.35);  // the clouds drift ahead of it
		float cloud = smoothstep(0.55, 0.75, noise(air * vec3(3.0, 7.0, 3.0) + 31.0) * 0.7 + noise(air * 11.0) * 0.3);
		ground = mix(ground, vec3(0.95), cloud * 0.8);
		float lit = smoothstep(-0.15, 0.6, dot(ball, normalize(vec3(0.65, 0.35, 0.55))));
		float rim = pow(1.0 - ball.z, 2.5);
		colour = ground * (0.03 + lit) + vec3(0.25, 0.55, 1.0) * rim * (0.1 + lit) * 0.9;
	} else {
		colour += vec3(0.2, 0.45, 1.0) * pow(max(0.0, 1.0 - (edge - 1.0) * 3.5), 3.0) * 0.35;
	}
	COLOR = colour;
	}
}
