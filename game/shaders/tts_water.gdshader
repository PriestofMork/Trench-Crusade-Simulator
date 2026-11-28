// Water for TTS river and pond pieces (brief 017 follow-up): an approximation
// of NatureManufacture-style river shaders from the piece's own textures.
// See-through murky water: a deep/shallow colour mixed by a slowly drifting
// noise, two normal-map layers flowing past each other for ripples, a faint
// foam, a little glow from the shallow colour, and sharp highlights.
// Coordinates are world inches, so the ripples keep their size however the
// TTS plane was scaled. The importer writes a ShaderMaterial per water piece
// (assets/private/kit/<id>/<id>_water.tres) with these parameters filled in.
shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, specular_schlick_ggx;

uniform vec3 deep : source_color = vec3(0.05, 0.13, 0.03);
uniform vec3 shallow : source_color = vec3(0.24, 0.41, 0.28);
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D foam_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_texture : hint_default_black, filter_linear_mipmap, repeat_enable;
// Repeats per foot of table (the TTS material's tiling, read as per 12").
uniform float normal_tiling = 2.0;
uniform float foam_tiling = 3.0;
uniform float noise_tiling = 2.0;
// Flow speed, repeats per second.
uniform float speed = 0.2;
uniform float normal_scale = 0.9;
uniform float opacity : hint_range(0.0, 1.0) = 0.6;
uniform float foam_strength : hint_range(0.0, 1.0) = 0.12;
uniform float glow : hint_range(0.0, 1.0) = 0.02;

varying vec2 world_xz;

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz / 12.0;
}

void fragment() {
	float t = TIME * speed * 0.1;
	vec2 flow = vec2(t, t * 0.35);
	vec3 n1 = texture(normal_texture, world_xz * normal_tiling + flow).rgb;
	vec3 n2 = texture(normal_texture, world_xz * normal_tiling * 1.7 - flow * 1.3 + vec2(0.37, 0.11)).rgb;
	NORMAL_MAP = mix(n1, n2, 0.5);
	NORMAL_MAP_DEPTH = normal_scale;
	float noise = texture(noise_texture, world_xz * noise_tiling * 0.5 + flow * 0.5).r;
	float foam = texture(foam_texture, world_xz * foam_tiling - flow * 0.7).r * noise;
	vec3 water = mix(deep, shallow, clamp(noise * 0.8, 0.0, 1.0));
	ALBEDO = mix(water, vec3(0.85), foam * foam_strength);
	EMISSION = shallow * glow;
	ROUGHNESS = 0.18;
	SPECULAR = 0.35;
	ALPHA = clamp(opacity + foam * foam_strength, 0.0, 1.0);
}
