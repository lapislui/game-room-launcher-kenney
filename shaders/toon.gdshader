shader_type spatial;
render_mode diffuse_lambert, cull_back;
// Drawn-style shading for the characters: flat colour, one hard step into a
// cool shade, a small hard glint on gold and hair. Colour comes from a small
// palette by UV.x, and UV.y is how much it shines (3: it glows). The face is a picture, eyes
// open on its left half and shut on its right.

uniform sampler2D paint : source_color, filter_nearest, hint_default_white;
uniform sampler2D face : source_color, filter_linear_mipmap, hint_default_white;
uniform bool is_face = false;
uniform float shut = 0.0;
uniform float glow = 0.0; // how much of its own colour it gives off
uniform float most = 0.52; // the brightest a lamp or the sun can make it, so faces keep their colour
uniform float around = 0.45; // how much of the light from all round it takes
uniform vec3 shade : source_color = vec3(0.60, 0.56, 0.74);

varying float shine;

void fragment() {
	vec3 tint = texture(paint, vec2(UV.x, 0.5)).rgb;
	shine = UV.y;
	if (is_face) {
		tint = texture(face, vec2(UV.x + (shut > 0.5 ? 0.5 : 0.0), UV.y)).rgb;
		shine = 0.0;
	}
	ALBEDO = tint;
	float lamp = step(1.5, shine); // a shine over 1.5 is a light
	shine *= 1.0 - lamp;
	EMISSION = tint * max(glow, lamp);
	AO = around;
	AO_LIGHT_AFFECT = 0.0;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float lit = smoothstep(0.02, 0.09, facing) * smoothstep(0.15, 0.4, ATTENUATION / max(ATTENUATION, 1.0) + (LIGHT_IS_DIRECTIONAL ? 0.0 : 1.0));
	float reach = LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION;
	vec3 sun = LIGHT_COLOR / PI * 0.7;
	sun *= most / max(most, max(sun.r, max(sun.g, sun.b)));
	DIFFUSE_LIGHT += mix(shade * 0.5, vec3(1.0), lit) * sun * reach;
	float glint = smoothstep(0.90, 0.93, dot(NORMAL, normalize(LIGHT + VIEW)));
	SPECULAR_LIGHT += glint * shine * lit * sun * reach * 0.9;
}
