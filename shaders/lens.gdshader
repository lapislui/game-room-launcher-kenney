shader_type canvas_item;
// What a lens does to the picture: when you're hit, the colours come apart
// towards the edges for a moment; behind a menu, it goes out of focus.

uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform float split = 0.0;
uniform float blur = 0.0; // 0..1

// Two rings of eight over a smaller copy of the picture: smooth, not blocky.
vec3 soft(vec2 uv, vec2 pixel) {
	if (blur < 0.01) {
		return textureLod(screen, uv, 0.0).rgb;
	}
	vec2 px = pixel * blur / (pixel.y * 540.0);
	vec3 sum = textureLod(screen, uv, blur * 2.0).rgb;
	for (int i = 0; i < 8; i++) {
		vec2 way = vec2(cos(float(i) * 0.785398), sin(float(i) * 0.785398));
		sum += textureLod(screen, uv + way * px * 3.0, blur * 2.0).rgb;
		sum += textureLod(screen, uv + way.yx * px * 6.0, blur * 2.0).rgb;
	}
	return sum / 17.0;
}

void fragment() {
	vec2 from_middle = SCREEN_UV - 0.5;
	vec2 off = from_middle * dot(from_middle, from_middle) * split * 0.09;
	vec3 here = soft(SCREEN_UV, SCREEN_PIXEL_SIZE);
	if (split > 0.0) {
		here.r = textureLod(screen, SCREEN_UV + off, 0.0).r;
		here.b = textureLod(screen, SCREEN_UV - off, 0.0).b;
	}
	COLOR = vec4(here, 1.0);
}
