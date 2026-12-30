shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec2 chamber_center = vec2(0.0, 0.0);
uniform float chamber_radius : hint_range(0.5, 3.0, 0.05) = 1.2;
uniform float chamber_pulse : hint_range(0.0, 2.0, 0.02) = 0.0;
uniform vec3 player_pos = vec3(0.0, 0.0, 3.5);

uniform float tile_spacing : hint_range(0.25, 2.5, 0.05) = 1.0;
uniform vec4 tile_color_a : source_color = vec4(0.062, 0.086, 0.124, 1.0);
uniform vec4 tile_color_b : source_color = vec4(0.050, 0.072, 0.106, 1.0);
uniform vec4 seam_color : source_color = vec4(0.11, 0.50, 0.88, 1.0);
uniform vec4 glow_color : source_color = vec4(0.24, 0.84, 1.0, 1.0);

varying vec3 world_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float grid_line_aa(vec2 coord, float spacing, float width_world, float fade_dist) {
	vec2 p = coord / max(spacing, 0.001);
	vec2 fw = max(fwidth(p), vec2(0.0005));
	// Keep minimum line half-width in screen pixels so lines never shimmer or break up at grazing angles.
	vec2 half_w = max(vec2(width_world / max(spacing, 0.001)), fw * 0.95);
	vec2 g = abs(fract(p - 0.5) - 0.5);
	vec2 lx = 1.0 - smoothstep(half_w - fw * 0.65, half_w + fw * 0.85, g);
	// Fade out cleanly when a tile becomes sub-pixel to prevent moire.
	float nyquist = 1.0 - smoothstep(0.18, 0.42, max(fw.x, fw.y));
	return max(lx.x, lx.y) * nyquist * fade_dist;
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pos = world_pos.xz;
	vec2 cell_id = floor(pos / tile_spacing);
	float checker = mod(cell_id.x + cell_id.y, 2.0);
	float cell_var = (hash21(cell_id + 13.7) - 0.5) * 0.012;
	// Subtle procedural micro-grain for stone/resin cleanroom floor tiles.
	float grain = (value_noise(pos * 6.5) * 0.6 + value_noise(pos * 19.0) * 0.4 - 0.5);
	vec3 base = mix(tile_color_a.rgb, tile_color_b.rgb, checker * 0.72);
	base += cell_var + grain * 0.016;

	float dist = length(pos - chamber_center);
	float dist_fade = 1.0 - smoothstep(4.2, 8.2, dist);
	float major = grid_line_aa(pos, tile_spacing, 0.0075, mix(0.55, 1.0, dist_fade));
	float minor = grid_line_aa(pos, tile_spacing * 0.5, 0.0040, dist_fade) * 0.16;
	float bevel = grid_line_aa(pos, tile_spacing, 0.022, 1.0) * (1.0 - major);
	base *= mix(1.0, 0.78, bevel * 0.65);

	float fw_d = max(fwidth(dist), 0.004);
	// Smooth illuminated rings around the chamber (clamped minimum AA width prevents aliasing).
	float near_chamber = exp(-dist * dist * 0.10);
	float cr_w = max(0.016, fw_d * 1.15);
	float chamber_ring = 1.0 - smoothstep(cr_w - fw_d * 0.5, cr_w + fw_d * 1.35, abs(dist - (chamber_radius + 0.06)));
	float or_w = max(0.011, fw_d * 1.05);
	float outer_ring = (1.0 - smoothstep(or_w - fw_d * 0.5, or_w + fw_d * 1.35, abs(dist - 2.45))) * 0.36;
	float inner_pool = exp(-dist * dist * 0.62) * (0.20 + chamber_pulse * 0.16);

	float pdist = length(pos - player_pos.xz);
	float player_halo = exp(-pdist * pdist * 1.1) * 0.04;

	ALBEDO = base;
	METALLIC = 0.08;
	SPECULAR = 0.44;
	// Subtle specular tile variation broken up by micro-grain and darker grout bevels.
	ROUGHNESS = clamp(mix(0.58, 0.44, near_chamber) + grain * 0.10 + bevel * 0.24, 0.30, 0.88);

	vec3 em = seam_color.rgb * (major * (0.11 + near_chamber * 0.34) + minor * 0.10);
	em += glow_color.rgb * (chamber_ring * (0.82 + chamber_pulse * 0.55) + outer_ring * (0.48 + chamber_pulse * 0.25) + inner_pool + player_halo);
	EMISSION = em;
}
