shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
instance uniform float k = 0.0;
void fragment() {
	float r = length(UV - 0.5) * 2.0;
	float th = mix(0.35, 0.03, k);
	float a = smoothstep(1.0, 0.97, r) * smoothstep(1.0 - th - 0.05, 0.98, r);
	ALBEDO = mix(col.rgb, vec3(1.0), pow(a, 4.0) * 0.5) * 2.5 * col.a; ALPHA = a * (1.0 - k);
}
