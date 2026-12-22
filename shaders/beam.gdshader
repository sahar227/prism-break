shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
instance uniform float k = 0.0;
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(col.rgb, vec3(1.0), smoothstep(0.55, 1.0, f)) * 3.0;
	ALPHA = pow(f, 1.6) * (1.0 - k) * col.a;
}
