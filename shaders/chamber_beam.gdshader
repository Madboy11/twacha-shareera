shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

uniform vec4 beam_color : source_color = vec4(0.18, 0.76, 1.0, 1.0);
uniform float opacity : hint_range(0.0, 1.0, 0.01) = 0.36;
uniform float pulse_intensity : hint_range(0.0, 2.0, 0.02) = 0.0;
uniform float fade_power : hint_range(0.8, 5.0, 0.1) = 1.9;
uniform bool invert_y = false;

void fragment() {
	float v = invert_y ? UV.y : (1.0 - UV.y);
	float v_fade = pow(clamp(v, 0.0, 1.0), fade_power);
	float edge_rim = pow(clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 0.45);
	float rib = 0.78 + 0.22 * sin(UV.x * 6.283185 * 16.0 + TIME * 0.45);
	float shimmer = 0.88 + 0.12 * sin(TIME * 2.2 - v * 5.0);
	float alpha = v_fade * edge_rim * rib * shimmer * (opacity + pulse_intensity * 0.18);
	ALBEDO = beam_color.rgb * alpha * 1.75;
	ALPHA = clamp(alpha, 0.0, 1.0);
}
