shader_type spatial;
render_mode cull_back, depth_draw_opaque;

// vrihi_grain.glb imports into Godot 4.7 with glTF top-left V flip:
// bottom tip (y = 0.0) has UV.y = 1.0 and top tip (y = 0.55) has UV.y = 0.0.
// Flipping to v = 1.0 - UV.y gives 0.0 at bottom -> 1.0 at top.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform bool use_albedo_tex = true;
uniform bool use_normal_tex = true;
uniform bool use_roughness_tex = true;

uniform vec4 albedo_color : source_color = vec4(1.0, 0.96, 0.88, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.42;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.65;

uniform float divisions : hint_range(1.0, 32.0) = 18.0;
uniform int glow_index = 0;
uniform int glow_count = 1;
uniform float reveal_progress : hint_range(0.0, 1.0) = 1.0;

uniform float line_thickness_px : hint_range(0.5, 4.5) = 1.45;
uniform vec4 line_color : source_color = vec4(0.11, 0.08, 0.05, 1.0);
uniform vec4 glow_color : source_color = vec4(1.0, 0.70, 0.14, 1.0);
uniform float glow_intensity : hint_range(0.0, 6.0) = 3.2;
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.8;
uniform float dim_unlit : hint_range(0.0, 0.75) = 0.36;
uniform float whole_glow_strength : hint_range(0.0, 2.5) = 0.0;

void fragment() {
	vec3 base_col = albedo_color.rgb;
	if (use_albedo_tex) {
		base_col *= texture(albedo_tex, UV).rgb;
	}

	float rough = roughness_val;
	if (use_roughness_tex) {
		rough *= texture(roughness_tex, UV).g;
	}

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, UV).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}

	float v = clamp(1.0 - UV.y, 0.0, 1.0);
	float from_top = 1.0 - v;
	float div_n = max(floor(divisions + 0.5), 1.0);

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 2.4);
	float pulse = 0.88 + 0.12 * sin(TIME * pulse_speed);

	float divider_mask = 0.0;
	if (div_n > 1.5 && reveal_progress > 0.001) {
		float scaled = v * div_n;
		float f = fract(scaled);
		float dist = min(f, 1.0 - f);
		float fw = max(fwidth(scaled), 0.004);
		float raw_line = 1.0 - smoothstep(0.0, fw * line_thickness_px, dist);
		// Skip extreme tips so ends do not cap black.
		float tip_fade = smoothstep(0.006, 0.022, v) * (1.0 - smoothstep(0.978, 0.994, v));
		float rev_mask = reveal_progress >= 0.999 ? 1.0 : (1.0 - smoothstep(reveal_progress - 0.025, reveal_progress + 0.025, from_top));
		divider_mask = raw_line * tip_fade * rev_mask;
	}

	float in_glow = 0.0;
	if (glow_index >= 0 && glow_count > 0 && reveal_progress > 0.02) {
		float band_from_top = clamp(floor(from_top * div_n), 0.0, div_n - 1.0);
		float g_start = float(glow_index) - 0.01;
		float g_end = float(glow_index + glow_count) - 0.01;
		if (band_from_top >= g_start && band_from_top < g_end) {
			in_glow = reveal_progress >= 0.999 ? 1.0 : smoothstep(0.08, 0.55, reveal_progress);
		}
	}

	// Highlighted slice receives crisp warm golden rim + soft interior luminescence.
	vec3 col = mix(base_col * (1.0 - dim_unlit), base_col * 1.15 + glow_color.rgb * 0.25, in_glow);
	col = mix(col, line_color.rgb, divider_mask);

	vec3 em = glow_color.rgb * in_glow * (0.62 + fresnel * 0.65) * glow_intensity * pulse * (1.0 - divider_mask);
	em += glow_color.rgb * whole_glow_strength * (0.14 + fresnel * 0.55) * pulse;
	// Subtle rim sheen on unlit rice grain so silhouette pops in dark lab chamber.
	em += vec3(0.95, 0.88, 0.68) * fresnel * 0.14 * (1.0 - in_glow);

	ALBEDO = col;
	ROUGHNESS = mix(clamp(rough, 0.12, 1.0), 0.24, in_glow);
	METALLIC = 0.02;
	EMISSION = em;
}
