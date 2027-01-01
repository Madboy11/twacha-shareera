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

// Custom void light() removed for Quest 3 Mobile Vulkan XR compatibility (prevents stereo shader compile/hang on startup).

