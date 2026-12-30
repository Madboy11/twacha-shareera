shader_type spatial;
render_mode unshaded, cull_back, depth_draw_opaque;

// 4-tap rotated-grid supersampled downsample (RGSS) for crisp SubViewport UI panels
// on both Desktop Vulkan and Quest 3 Mobile Vulkan (ViewportTextures do not generate mipmaps).
uniform sampler2D panel_tex : source_color, filter_linear, repeat_disable;
uniform vec4 tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);

void fragment() {
	vec2 tex_sz = vec2(textureSize(panel_tex, 0));
	vec2 dx = dFdx(UV);
	vec2 dy = dFdy(UV);
	float footprint = max(length(dx * tex_sz), length(dy * tex_sz));
	// Blend from sharp 1-tap close up to 4-tap RGSS (plus wider 5th tap when far) to stop stroke dropout.
	vec3 center = texture(panel_tex, UV).rgb;
	if (footprint > 0.72) {
		float spread = clamp(footprint * 0.42, 0.35, 1.15);
		vec2 sx = dx * spread;
		vec2 sy = dy * spread;
		vec3 c0 = texture(panel_tex, clamp(UV - sx * 0.75 - sy * 0.25, vec2(0.0), vec2(1.0))).rgb;
		vec3 c1 = texture(panel_tex, clamp(UV + sx * 0.25 - sy * 0.75, vec2(0.0), vec2(1.0))).rgb;
		vec3 c2 = texture(panel_tex, clamp(UV + sx * 0.75 + sy * 0.25, vec2(0.0), vec2(1.0))).rgb;
		vec3 c3 = texture(panel_tex, clamp(UV - sx * 0.25 + sy * 0.75, vec2(0.0), vec2(1.0))).rgb;
		vec3 rgss = (c0 + c1 + c2 + c3 + center) * 0.20;
		float w = smoothstep(0.72, 1.45, footprint);
		ALBEDO = mix(center, rgss, w) * tint.rgb;
	} else {
		ALBEDO = center * tint.rgb;
	}
}
