shader_type spatial;
// The mine's rock: one flat colour per face, lit in steps, with the crystals'
// light painted in (it costs nothing). COLOR is the rock; UV and UV2.x are
// the red, green and blue of the light on that face.

varying vec3 painted;

vec3 to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) / 1.055, vec3(2.4)), c / 12.92, lessThan(c, vec3(0.04045)));
}

void vertex() {
	painted = vec3(UV, UV2.x);
}

void fragment() {
	vec3 rock = to_linear(COLOR.rgb);
	ALBEDO = rock;
	EMISSION = rock * painted;
	ROUGHNESS = 1.0;
	SPECULAR = 0.0;
}

void light() {
	float facing = smoothstep(0.0, 0.07, dot(NORMAL, LIGHT));
	float reach = LIGHT_IS_DIRECTIONAL ? ATTENUATION : ceil(min(ATTENUATION, 1.0) * 5.0 - 0.15) / 5.0;
	DIFFUSE_LIGHT += facing * max(reach, 0.0) * LIGHT_COLOR / PI;
}
