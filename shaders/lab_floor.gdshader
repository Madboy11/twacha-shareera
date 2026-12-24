shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform vec2 chamber_center = vec2(0.0, 0.0);
uniform float chamber_radius : hint_range(0.5, 3.0, 0.05) = 1.2;
uniform float chamber_pulse : hint_range(0.0, 2.0, 0.02) = 0.0;
uniform vec3 player_pos = vec3(0.0, 0.0, 3.5);

uniform float tile_spacing : hint_range(0.25, 2.5, 0.05) = 1.0;
uniform vec4 tile_color_a : source_color = vec4(0.055, 0.078, 0.115, 1.0);
uniform vec4 tile_color_b : source_color = vec4(0.048, 0.068, 0.102, 1.0);
uniform vec4 seam_color : source_color = vec4(0.11, 0.48, 0.86, 1.0);
uniform vec4 glow_color : source_color = vec4(0.24, 0.84, 1.0, 1.0);

varying vec3 world_pos;

float grid_line(vec2 coord, float spacing, float width_px) {
	vec2 p = coord / max(spacing, 0.001);
	vec2 fw = max(fwidth(p), vec2(0.0001));
	vec2 g = abs(fract(p - 0.5) - 0.5) / fw;
	float d = min(g.x, g.y);
	return 1.0 - smoothstep(width_px * 0.5, width_px * 0.5 + 1.0, d);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pos = world_pos.xz;
	vec2 cell_id = floor(pos / tile_spacing);
	float checker = mod(cell_id.x + cell_id.y, 2.0);
	vec3 base = mix(tile_color_a.rgb, tile_color_b.rgb, checker * 0.65);

	float major = grid_line(pos, tile_spacing, 1.3);
	float minor = grid_line(pos, tile_spacing * 0.5, 0.8) * 0.25;
	float dist = length(pos - chamber_center);
	float fw_d = max(fwidth(dist), 0.003);

	// Subtle illuminated seam lines intensify near the experiment chamber
	float near_chamber = exp(-dist * dist * 0.10);
	float chamber_ring = 1.0 - smoothstep(0.015, 0.015 + fw_d * 1.4, abs(dist - (chamber_radius + 0.06)));
	float outer_ring = (1.0 - smoothstep(0.010, 0.010 + fw_d * 1.4, abs(dist - 2.45))) * 0.42;
	float inner_pool = exp(-dist * dist * 0.55) * (0.28 + chamber_pulse * 0.22);

	// Subtle proximity ring where the player stands
	float pdist = length(pos - player_pos.xz);
	float player_halo = exp(-pdist * pdist * 1.1) * 0.06;

	ALBEDO = base;
	METALLIC = 0.06;
	ROUGHNESS = mix(0.62, 0.50, near_chamber);

	vec3 em = seam_color.rgb * (major * (0.14 + near_chamber * 0.42) + minor * 0.12);
	em += glow_color.rgb * (chamber_ring * (0.95 + chamber_pulse * 0.8) + outer_ring * (0.55 + chamber_pulse * 0.3) + inner_pool + player_halo);
	EMISSION = em;
}
