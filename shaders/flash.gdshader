shader_type spatial;
render_mode unshaded, blend_add, cull_back, depth_draw_never, shadows_disabled;
instance uniform vec4 col : source_color = vec4(1.0);
instance uniform float k = 0.0;
varying vec3 p;
float n(vec3 q) { return sin(q.x * 5.0 + k * 9.0) * sin(q.y * 6.0 - k * 7.0) * sin(q.z * 5.5 + 2.0); }
void vertex() { p = VERTEX; VERTEX += NORMAL * n(VERTEX * 1.7) * 0.18; }
void fragment() {
	float f = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float d = n(p * 2.6) * 0.5 + 0.5;
	float a = smoothstep(k * 1.25 - 0.25, k * 1.25, d + 0.12) * (1.0 - k);
	ALBEDO = mix(col.rgb, vec3(1.0), pow(f, 2.0) * (1.0 - k)) * 2.2; ALPHA = a * mix(1.0, f, 0.35) * mix(0.18, 1.0, smoothstep(1.5, 9.0, -VERTEX.z));
}
