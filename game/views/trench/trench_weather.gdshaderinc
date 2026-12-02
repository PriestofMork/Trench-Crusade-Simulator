// Mud on the parts of trenches (brief 021b), shared by their shaders.
const vec3 MUD = vec3(0.0545, 0.0343, 0.0194); // (66, 52, 38)

uniform sampler2D dirt : repeat_enable, filter_linear_mipmap;

// Cloudy noise at a place in the world, 0 to 1.
float clouds(vec3 p, float scale) {
	vec2 at = vec2(p.x + p.z * 0.37, p.y * 1.3 + p.z - p.x * 0.21) * scale / 8.0;
	return texture(dirt, at).r;
}

// How muddy a place is: in patches, where it is closed in, on top, and at the
// bottom of the trench (height above the floor).
float mud_amount(vec3 p, float up, float open, float height, float splash) {
	float f = 0.55 * smoothstep(0.5, 0.64, clouds(p, 2.2));
	f += 0.30 * smoothstep(0.47, 0.67, clouds(p + vec3(3.0, 5.0, 1.0), 9.0));
	f += 1.44 * (1.0 - open);
	f += 0.45 * smoothstep(0.4, 0.95, up);
	f += 0.90 * clamp(1.0 - height / splash, 0.0, 1.0);
	return smoothstep(0.2, 0.75, f) * 0.85;
}

// A bumpy normal without stored tangents.
vec3 bumped(vec3 n, vec3 view_place, vec2 uv, vec2 bump) {
	vec3 px = dFdx(view_place);
	vec3 py = dFdy(view_place);
	vec2 ux = dFdx(uv);
	vec2 uy = dFdy(uv);
	vec3 a = cross(py, n);
	vec3 b = cross(n, px);
	vec3 t = a * ux.x + b * uy.x;
	vec3 s = a * ux.y + b * uy.y;
	float m = inversesqrt(max(max(dot(t, t), dot(s, s)), 1e-12));
	return normalize(n + (t * bump.x + s * bump.y) * m);
}
