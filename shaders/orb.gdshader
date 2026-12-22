shader_type spatial;
render_mode unshaded, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(col.rgb * 2.6, vec3(1.6), smoothstep(0.72, 0.95, f));
}
