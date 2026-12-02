// The earth of trenches (brief 021b), projected along the world axes. What
// faces up takes on the ground texture of the map, so it joins the ground.
shader_type spatial;

uniform sampler2D mud : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform sampler2D mud_normal : repeat_enable, filter_linear_mipmap;
uniform sampler2D ground : source_color, repeat_enable, filter_linear_mipmap_anisotropic;
uniform bool has_ground = false;
uniform vec3 ground_colour : source_color = vec3(0.36, 0.31, 0.24);
uniform float ground_tile = 12.0;

const float TILE = 3.5;
const vec3 TINT = vec3(0.87, 0.74, 0.64);

varying vec3 place;
varying vec3 world_normal;

void vertex() {
	place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = NORMAL;
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec3 w = pow(abs(n), vec3(4.0));
	w /= w.x + w.y + w.z;
	vec2 ux = place.zy / TILE;
	vec2 uy = place.xz / TILE;
	vec2 uz = place.xy / TILE;
	vec3 colour = (texture(mud, ux).rgb * w.x + texture(mud, uy).rgb * w.y + texture(mud, uz).rgb * w.z) * TINT;
	vec2 bx = texture(mud_normal, ux).rg * 2.0 - 1.0;
	vec2 by = texture(mud_normal, uy).rg * 2.0 - 1.0;
	vec2 bz = texture(mud_normal, uz).rg * 2.0 - 1.0;
	vec3 bump = vec3(0.0, bx.y, bx.x) * w.x + vec3(by.x, 0.0, by.y) * w.y + vec3(bz.x, bz.y, 0.0) * w.z;
	float top = smoothstep(0.72, 0.95, n.y);
	vec3 land = has_ground ? texture(ground, place.xz / ground_tile).rgb : ground_colour;
	ALBEDO = mix(colour, land, top) * mix(0.55, 1.0, COLOR.a);
	ROUGHNESS = mix(0.6, 1.0, top);
	SPECULAR = mix(0.4, 0.5, top);
	NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(bump * 1.2 * (1.0 - top), 0.0)).xyz);
}
