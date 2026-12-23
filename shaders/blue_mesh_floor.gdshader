shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_back;

uniform vec2 zone_center = vec2(0.0, 0.0);
uniform float visible_radius : hint_range(1.0, 50.0, 0.1) = 10.0;
uniform float fade_start_ratio : hint_range(0.1, 0.95, 0.01) = 0.72;
uniform float walk_radius : hint_range(0.5, 45.0, 0.01) = 7.071;
uniform vec3 player_pos = vec3(0.0, 0.0, 2.65);

uniform float major_spacing : hint_range(0.25, 4.0, 0.05) = 1.0;
uniform float minor_spacing : hint_range(0.1, 2.0, 0.05) = 0.25;
uniform float major_line_width : hint_range(0.5, 4.0, 0.1) = 1.35;
uniform float minor_line_width : hint_range(0.5, 3.0, 0.1) = 0.95;

uniform vec4 line_color : source_color = vec4(0.10, 0.58, 1.0, 1.0);
uniform vec4 minor_line_color : source_color = vec4(0.03, 0.24, 0.65, 1.0);
uniform vec4 fill_color : source_color = vec4(0.006, 0.03, 0.10, 1.0);
uniform vec4 boundary_color : source_color = vec4(0.28, 0.86, 1.0, 1.0);
uniform float emission_strength : hint_range(0.2, 4.0, 0.05) = 1.25;
uniform float fill_alpha : hint_range(0.0, 0.5, 0.01) = 0.05;
uniform float pulse_speed : hint_range(0.0, 4.0, 0.1) = 1.1;

varying vec3 world_pos;

float grid_line(vec2 coord, float spacing, float width_px) {
	vec2 p = coord / max(spacing, 0.001);
	vec2 fw = max(fwidth(p), vec2(0.0001));
	vec2 g = abs(fract(p - 0.5) - 0.5) / fw;
	float d = min(g.x, g.y);
	return 1.0 - smoothstep(width_px * 0.5, width_px * 0.5 + 1.0, d);
}

float grid_node(vec2 coord, float spacing, float radius_m) {
	vec2 cell = fract(coord / max(spacing, 0.001) + 0.5) - 0.5;
	float d = length(cell * spacing);
	float fw = max(fwidth(d), 0.001);
	return 1.0 - smoothstep(radius_m, radius_m + fw * 1.5, d);
}

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 pos = world_pos.xz;
	vec2 rel = pos - zone_center;
	float dist = length(rel);
	float fade_start = visible_radius * clamp(fade_start_ratio, 0.05, 0.95);
	float raw_fade = 1.0 - smoothstep(fade_start, visible_radius, dist);
	float radial_fade = pow(clamp(raw_fade, 0.0, 1.0), 1.65);

	float cam_dist = length(CAMERA_POSITION_WORLD.xz - pos);
	float minor_fade = 1.0 - smoothstep(4.5, 12.0, cam_dist);

	float major = grid_line(pos, major_spacing, major_line_width);
	float minor = grid_line(pos, minor_spacing, minor_line_width) * minor_fade * 0.42;
	float nodes = grid_node(pos, major_spacing, 0.028) * 0.65;

	float dist_fw = max(fwidth(dist), 0.002);
	float boundary_ring = 1.0 - smoothstep(0.015, 0.015 + dist_fw * 1.4, abs(dist - walk_radius));
	float inner_glow_band = exp(-pow((dist - walk_radius) / 0.18, 2.0)) * 0.18;

	float player_edge_gap = abs(length(player_pos.xz - zone_center) - walk_radius);
	float near_edge = 1.0 - smoothstep(0.15, 0.95, player_edge_gap);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed * 2.0);
	float player_arc = exp(-length(pos - player_pos.xz) * 0.9) * near_edge;

	float center_pool = exp(-dist * dist * 0.55) * 0.24;
	float center_ring = (1.0 - smoothstep(0.009, 0.009 + dist_fw * 1.3, abs(dist - 0.80))) * 0.52;

	vec3 grid_rgb = fill_color.rgb;
	grid_rgb += minor_line_color.rgb * minor * emission_strength;
	grid_rgb += line_color.rgb * (major * 0.92 + nodes + center_pool + center_ring) * emission_strength;
	grid_rgb += boundary_color.rgb * (boundary_ring * (0.95 + player_arc * 1.4) + inner_glow_band * (0.55 + player_arc * 1.5)) * emission_strength * pulse;

	float grid_alpha = (fill_alpha + minor * 0.40 + major * 0.82 + nodes * 0.58 + center_pool * 0.42 + center_ring * 0.60) * radial_fade;
	float ring_alpha = (boundary_ring * (0.90 + player_arc * 0.10) + inner_glow_band * (0.32 + player_arc * 0.60)) * max(radial_fade, 0.88 * step(dist, visible_radius * 0.92));

	ALBEDO = grid_rgb;
	ALPHA = clamp(max(grid_alpha, ring_alpha), 0.0, 1.0);
}
