shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;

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
uniform float ao_strength : hint_range(0.0, 1.0) = 0.55;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

uniform float sss_wrap : hint_range(0.0, 0.65) = 0.25;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.22;
uniform vec4 sss_color : source_color = vec4(0.96, 0.48, 0.34, 1.0);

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
		NORMAL_MAP_DEPTH = normal_strength * mix(1.0, 0.42, ghost_amount);
	}

	float ao_val = 1.0;
	if (use_ao_tex) {
		ao_val = mix(1.0, texture(ao_tex, uv).r, ao_strength * (1.0 - ghost_amount * 0.55));
	}

	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, rim_power);

	// Blend base surface toward translucent cool-neutral medical x-ray shell when ghosted.
	vec3 ghost_col = mix(base_col * 0.62, ghost_tint.rgb * 0.80, 0.44);
	vec3 albedo_out = mix(base_col, ghost_col, ghost_amount);
	albedo_out = mix(albedo_out, albedo_out * 1.10, focus_strength);

	vec3 emission_out = vec3(0.0);
	float ghost_rim = fresnel * ghost_amount * 0.48;
	emission_out += ghost_tint.rgb * ghost_rim;
	emission_out += rim_color.rgb * fresnel * rim_intensity;
	emission_out += rim_color.rgb * focus_strength * 0.06;
	emission_out += sss_color.rgb * base_col * sss_strength * (1.0 - ghost_amount) * 0.14;

	// Gentle traveling sensory pulse (Vedini + neural plexus).
	if (pulse_strength > 0.001) {
		float wave_phase = dot(v_local_pos, vec3(15.0, 5.0, 12.0)) - TIME * pulse_speed;
		float wave = pow(0.5 + 0.5 * sin(wave_phase), 4.0);
		float breath = 0.65 + 0.35 * sin(TIME * (pulse_speed * 0.45));
		float nerve_boost = is_nerve_detail ? 1.85 : 0.65;
		float p_amt = (wave * 0.72 + fresnel * 0.48) * breath * pulse_strength * nerve_boost;
		emission_out += pulse_color.rgb * p_amt;
	}

	if (summary_glow > 0.001) {
		emission_out += summary_color.rgb * (0.28 + fresnel * 0.85) * summary_glow;
	}

	float target_alpha = mix(1.0, clamp(ghost_alpha + fresnel * 0.22, 0.04, 0.62), ghost_amount);

	ALBEDO = albedo_out;
	ROUGHNESS = mix(clamp(rough, 0.08, 1.0), 0.38, ghost_amount);
	METALLIC = metallic_val * (1.0 - ghost_amount * 0.8);
	AO = ao_val;
	AO_LIGHT_AFFECT = 0.40;
	EMISSION = emission_out;
	ALPHA = target_alpha;
}
