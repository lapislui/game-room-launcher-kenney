shader_type canvas_item;
// Going from one planet to the other: a tunnel of light closes in, holds
// while the place is built, and opens again.

uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform float clock = 0.0;
uniform vec4 near_colour : source_color = vec4(0.65, 0.4, 1.0, 1.0);
uniform vec4 far_colour : source_color = vec4(0.3, 0.75, 1.0, 1.0);

void fragment() {
	vec2 at = UV - 0.5;
	at.x *= SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	float far = length(at);
	float turn = atan(at.y, at.x);
	float depth = 0.25 / max(far, 0.02) + clock * 1.4;
	float arms = 0.5 + 0.5 * sin(turn * 5.0 + depth * 3.0);
	float rings = 0.5 + 0.5 * sin(depth * 9.0 - turn * 2.0);
	vec3 colour = mix(near_colour.rgb, far_colour.rgb, arms) * (0.12 + 0.75 * arms * rings);
	colour *= smoothstep(0.02, 0.4, far);
	colour += vec3(0.75, 0.85, 1.0) * (1.0 - smoothstep(0.0, 0.09, far)) * 0.8;
	float open = (1.0 - amount) * 1.15;  // the hole you still see through
	COLOR = vec4(colour, smoothstep(open - 0.12, open + 0.02, far + 0.02) * step(0.001, amount));
}
