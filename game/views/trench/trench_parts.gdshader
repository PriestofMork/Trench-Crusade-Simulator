// The wood and metal of trench walls and duckboards (brief 021b). What UV2 and
// COLOR hold is in trench_mesh.gd.
shader_type spatial;
#include "trench_weather.gdshaderinc"

uniform sampler2DArray albedo_layers : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2DArray normal_layers : repeat_enable, filter_linear_mipmap;

varying vec3 place;
varying vec3 world_normal;
varying flat int kind;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
	kind = int(UV2.x + 0.5);
}

void fragment() {
	// Kinds: 0 board, 1 beam, 2 metal, 3 rusty metal, 5 plank, 7 paint.
	float layer = kind == 1 ? 1.0 : (kind == 2 ? 2.0 : (kind == 3 ? 3.0 : 0.0));
	vec3 colour = texture(albedo_layers, vec3(UV, layer)).rgb;
	vec2 bump = texture(normal_layers, vec3(UV, layer)).rg * 2.0 - 1.0;
	bool metal = kind == 2 || kind == 3;
	vec3 tint = vec3(1.3, 0.98, 0.72);
	if (kind == 1) {
		tint = vec3(0.54, 0.253, 0.143);
	} else if (kind == 5) {
		tint = vec3(0.95, 0.68, 0.45);
	} else if (metal) {
		tint = vec3(0.42);
	}
	colour *= tint * (0.4 + 1.2 * COLOR.r);
	float amount;
	if (kind == 5) {
		// Trodden: most in the middle, some cleaner patches, wood at the ends.
		float f = 1.15 - 0.75 * smoothstep(0.35, 1.0, abs(UV2.y));
		f += 0.8 * (clouds(place, 5.0) - 0.5) - 0.7 * smoothstep(0.45, 0.75, clouds(place + vec3(9.0, 0.0, 4.0), 2.6));
		amount = smoothstep(0.1, 0.95, f + (1.0 - COLOR.a)) * 0.85;
	} else {
		amount = mud_amount(place, world_normal.y, COLOR.a, UV2.y, kind == 1 ? 0.6 : 0.45);
		if (kind == 7) {
			float worn = smoothstep(0.42, 0.6, clouds(place, 14.0));
			colour = mix(colour, vec3(0.45, 0.43, 0.38), (1.0 - worn) * 0.85);
		}
	}
	ALBEDO = mix(colour, MUD * (0.8 + 0.5 * clouds(place, 12.0)), amount);
	AO = mix(0.6, 1.0, smoothstep(0.6, 1.0, COLOR.a)) * (kind == 5 ? 1.0 : mix(0.65, 1.0, smoothstep(0.0, 0.5, UV2.y)));
	AO_LIGHT_AFFECT = 0.6;
	ROUGHNESS = metal ? mix(0.6, 0.85, amount) : 0.9;
	METALLIC = metal ? 0.25 * (1.0 - amount) : 0.0;
	SPECULAR = metal ? 0.4 : 0.15;
	NORMAL = bumped(normalize(NORMAL), VERTEX, UV, bump * vec2(1.0, -1.0) * (1.0 - 0.6 * amount));
}
