shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 core_color : source_color = vec4(0.32, 0.90, 1.0, 1.0);
uniform vec4 outer_color : source_color = vec4(0.08, 0.45, 0.98, 1.0);
uniform float emission_strength : hint_range(0.2, 6.0, 0.05) = 2.0;
uniform float pulse_intensity : hint_range(0.0, 2.0, 0.02) = 0.0;
uniform float spin_speed : hint_range(-2.0, 2.0, 0.05) = 0.25;
uniform float fill_glow : hint_range(0.0, 1.0, 0.02) = 0.24;

void fragment() {
	vec2 p = (UV - 0.5) * 2.0;
	float r = length(p);
	float angle = atan(p.y, p.x);

	float fw = max(fwidth(r), 0.004);
	// Primary thick circular chamber emitter ring near outer edge
	float main_ring = exp(-pow((r - 0.87) / 0.036, 2.0));
	float core_line = 1.0 - smoothstep(0.010, 0.010 + fw * 1.4, abs(r - 0.87));

	// Inner fine calibration ring
	float inner_ring = (1.0 - smoothstep(0.006, 0.006 + fw * 1.4, abs(r - 0.64))) * 0.55;

	// Slowly rotating dashed technical arc
	float seg_angle = angle + TIME * spin_speed;
	float seg_mask = smoothstep(0.15, 0.30, sin(seg_angle * 12.0));
	float dash_ring = (1.0 - smoothstep(0.009, 0.009 + fw * 1.4, abs(r - 0.76))) * seg_mask * 0.48;

	// Soft radial light pool inside the circle
	float pool = exp(-r * r * 1.8) * fill_glow;
	float outer_clip = 1.0 - smoothstep(0.95, 1.0, r);
	float breath = 0.90 + 0.10 * sin(TIME * 2.1);
	float energy = (emission_strength + pulse_intensity * 1.15) * breath;

	float intensity = (main_ring * 0.85 + core_line * 1.05 + inner_ring + dash_ring + pool) * outer_clip;
	vec3 rgb = mix(outer_color.rgb, core_color.rgb, clamp(core_line * 0.8 + main_ring * 0.55, 0.0, 1.0));
	ALBEDO = rgb * intensity * energy;
	ALPHA = clamp(intensity, 0.0, 1.0);
}
