// The sandbags on trench walls (brief 021b).
shader_type spatial;
#include "trench_weather.gdshaderinc"

uniform sampler2D albedo : source_color, repeat_enable, filter_linear_mipmap;
uniform sampler2D normals : repeat_enable, filter_linear_mipmap;
uniform vec3 tint = vec3(1.0);

varying vec3 place;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 bump = texture(normals, UV).rg * 2.0 - 1.0;
	vec3 colour = texture(albedo, UV).rgb * tint * (0.55 + 0.9 * COLOR.r);
	float f = 0.55 * smoothstep(0.5, 0.66, clouds(place, 2.2));
	f += 0.3 * smoothstep(0.47, 0.67, clouds(place + vec3(3.0, 5.0, 1.0), 9.0)) + 1.2 * (1.0 - COLOR.a);
	ALBEDO = mix(colour, MUD, smoothstep(0.2, 0.9, f) * 0.6);
	AO = mix(0.5, 1.0, COLOR.a);
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = 0.95;
	SPECULAR = 0.1;
	NORMAL = bumped(normalize(NORMAL), VERTEX, UV, bump * vec2(1.0, -1.0));
}
