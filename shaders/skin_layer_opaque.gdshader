shader_type spatial;
render_mode cull_back, depth_draw_opaque;

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D ao_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;

uniform bool use_albedo_tex = true;
uniform bool use_normal_tex = true;
uniform bool use_roughness_tex = true;
uniform bool use_ao_tex = false;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float roughness_val : hint_range(0.0, 1.0) = 0.65;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 1.0;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.72;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

// Warm organic tissue subsurface-wrap & moist tissue sheen (Quest 3 Mobile Vulkan fast).
uniform float sss_wrap : hint_range(0.0, 0.65) = 0.28;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.36;
uniform vec4 sss_color : source_color = vec4(0.96, 0.42, 0.28, 1.0);
uniform float coat_sheen : hint_range(0.0, 1.0) = 0.22;

uniform vec4 rim_color : source_color = vec4(0.24, 0.94, 0.78, 1.0);
uniform float rim_power : hint_range(0.5, 8.0) = 2.6;
uniform float rim_intensity : hint_range(0.0, 4.0) = 0.0;
uniform float focus_strength : hint_range(0.0, 1.0) = 0.0;

uniform float ghost_amount : hint_range(0.0, 1.0) = 0.0;
uniform float ghost_alpha : hint_range(0.02, 0.65) = 0.14;
uniform vec4 ghost_tint : source_color = vec4(0.52, 0.78, 0.96, 1.0);

uniform float pulse_strength : hint_range(0.0, 2.5) = 0.0;
uniform float pulse_speed : hint_range(0.2, 8.0) = 2.4;
uniform vec4 pulse_color : source_color = vec4(0.28, 0.98, 0.72, 1.0);
uniform bool is_nerve_detail = false;

uniform float summary_glow : hint_range(0.0, 3.0) = 0.0;
uniform vec4 summary_color : source_color = vec4(0.28, 0.92, 1.0, 1.0);

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec2 uv = UV * uv_scale + uv_offset;
	vec3 base_col = albedo_color.rgb;
	if (use_albedo_tex) {
		base_col *= texture(albedo_tex, uv).rgb;
	}

	float rough = roughness_val;
	if (use_roughness_tex) {
		rough *= texture(roughness_tex, uv).g;
	}

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength;
	}

	float ao_val = 1.0;
	if (use_ao_tex) {
		ao_val = mix(1.0, texture(ao_tex, uv).r, ao_strength);
	}

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);

	vec3 albedo_out = mix(base_col, base_col * 1.05, focus_strength);

	vec3 emission_out = vec3(0.0);
	emission_out += rim_color.rgb * fresnel * rim_intensity;

	// Traveling sensory wave pulse for Vedini and nerve plexus.
	if (pulse_strength > 0.001) {
		float wave_phase = dot(v_local_pos, vec3(15.0, 5.0, 12.0)) - TIME * pulse_speed;
		float wave = pow(0.5 + 0.5 * sin(wave_phase), 6.0);
		float breath = 0.72 + 0.28 * sin(TIME * (pulse_speed * 0.45));
		float nerve_boost = is_nerve_detail ? 1.55 : 0.24;
		float p_amt = (wave * 0.85 + fresnel * 0.55) * breath * pulse_strength * nerve_boost;
		emission_out += pulse_color.rgb * p_amt;
	}

	if (summary_glow > 0.001) {
		emission_out += summary_color.rgb * (0.20 + fresnel * 0.80) * summary_glow;
	}

	// No ALPHA assignment: stays strictly in Mobile Vulkan opaque pass with early-Z and depth writes.
	ALBEDO = albedo_out;
	ROUGHNESS = clamp(rough, 0.16, 1.0);
	METALLIC = metallic_val;
	SPECULAR = 0.52;
	AO = ao_val;
	AO_LIGHT_AFFECT = 0.55;
	EMISSION = emission_out;
}

void light() {
	float ndl = dot(NORMAL, LIGHT);
	float wrap_ndl = clamp((ndl + sss_wrap) / (1.0 + sss_wrap), 0.0, 1.0);
	float lambert = max(ndl, 0.0);
	vec3 light_irr = (LIGHT_COLOR / PI) * ATTENUATION;

	// Soft warm subsurface terminator scatter (stronger on non-metallic living tissue).
	float sss_band = clamp(wrap_ndl - lambert, 0.0, 1.0) * 2.2;
	float view_back = pow(clamp(dot(VIEW, -LIGHT), 0.0, 1.0), 3.0) * 0.35;
	float tissue_mask = 1.0 - METALLIC * 0.85;
	vec3 sss_term = sss_color.rgb * (sss_band * 0.85 + view_back * (0.35 + 0.65 * wrap_ndl)) * sss_strength * tissue_mask;
	// Godot multiplies DIFFUSE_LIGHT by ALBEDO after light(); sss_term adds warm scatter energy directly to light response.
	DIFFUSE_LIGHT += light_irr * (lambert + (wrap_ndl - lambert) * 0.38 * tissue_mask + sss_term);

	// Energy-bounded Blinn-Phong + moist tissue coat lobe for crisp normal-map relief on Quest 3.
	vec3 half_vec = normalize(LIGHT + VIEW);
	float ndh = max(dot(NORMAL, half_vec), 0.0);
	float ndv = max(dot(NORMAL, VIEW), 0.001);
	float alpha_r = max(ROUGHNESS * ROUGHNESS, 0.04);
	float spec_pow = clamp(2.0 / (alpha_r * alpha_r) - 2.0, 4.0, 128.0);
	float spec_norm = (spec_pow + 2.0) / 8.0;
	float fresnel_s = 0.04 + 0.96 * pow(1.0 - max(dot(VIEW, half_vec), 0.0), 5.0);
	vec3 f0 = mix(vec3(fresnel_s), ALBEDO * max(fresnel_s, 0.65), METALLIC);
	vec3 base_spec = f0 * pow(ndh, spec_pow) * spec_norm * lambert * 0.35;
	float coat_lobe = pow(ndh, 52.0) * coat_sheen * (0.28 + 0.72 * pow(1.0 - ndv, 3.0)) * lambert;
	SPECULAR_LIGHT += clamp(light_irr * (base_spec + vec3(coat_lobe * 0.45)), vec3(0.0), vec3(8.0));
}

