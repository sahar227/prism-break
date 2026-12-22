shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
instance uniform float k = 0.0;
void fragment() {
	float s = 0.6 + 0.4 * sin(UV.x * 50.0 + TIME * 3.0) * sin(UV.y * 9.0 - TIME * 8.0);
	ALBEDO = col.rgb * 2.0; ALPHA = pow(UV.y, 1.5) * s * (1.0 - k) * col.a;
}
