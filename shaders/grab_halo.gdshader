shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

// Mobile-Vulkan-safe proximity / active-grab aura around SkinLayerBlock.
uniform vec4 halo_color : source_color = vec4(0.22, 0.90, 1.0, 1.0);
uniform float halo_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.1;
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.6;
uniform float pulse_amount : hint_range(0.0, 0.45) = 0.16;

void fragment() {
	float ndv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, fresnel_power);
	float pulse = 1.0 + sin(TIME * pulse_speed) * pulse_amount;
	float edge_band = smoothstep(0.08, 0.96, fresnel);
	ALBEDO = halo_color.rgb * (0.95 + 0.35 * fresnel);
	ALPHA = clamp((0.025 + edge_band * 0.56) * halo_alpha * pulse, 0.0, 0.50);
}
