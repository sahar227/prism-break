shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
instance uniform float k = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float edge = smoothstep(0.86, 0.9, r) * (1.0 - smoothstep(0.97, 1.0, r));
	float fill = (1.0 - smoothstep(k - 0.02, k, r)) * 0.45;
	float a = atan(UV.y - 0.5, UV.x - 0.5);
	float dash = step(0.35, fract(a * 2.546 + TIME));
	ALBEDO = col.rgb * 1.8; ALPHA = clamp(edge * dash + fill, 0.0, 1.0) * col.a;
}
