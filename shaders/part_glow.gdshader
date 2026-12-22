shader_type spatial;
// Browser particles: every instance carries its launch data and the motion is solved here. INSTANCE transform = velocity, (birth, seed), position.
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, skip_vertex_transform;
uniform float now = 0.0;
uniform bool streak = false;
varying float fade;
void vertex() {
	vec3 v0 = MODEL_MATRIX[0].xyz; vec4 q = INSTANCE_CUSTOM;   // size, life, gravity, drag
	float t = now - MODEL_MATRIX[1].x; float k = t / max(q.y, 0.01); float dg = max(q.w, 0.01);
	float e = exp(-dg * t); vec3 g = vec3(0.0, q.z / dg, 0.0);
	vec3 p = MODEL_MATRIX[3].xyz + (v0 + g) * (1.0 - e) / dg - g * t; vec3 v = (v0 + g) * e - g;
	float s = (k >= 0.0 && k < 1.0) ? q.x * (1.0 - k * k) : 0.0; fade = 1.0 - k;
	vec3 vp = (VIEW_MATRIX * vec4(p, 1.0)).xyz; vec3 up = vec3(0.0, 1.0, 0.0); vec3 rt = vec3(1.0, 0.0, 0.0);
	if (streak) { vec3 vv = mat3(VIEW_MATRIX) * v; rt = cross(vv, vp); rt = length(rt) > 0.001 ? normalize(rt) : vec3(1.0, 0.0, 0.0); up = normalize(vv + vec3(0.0, 0.0001, 0.0)); }
	VERTEX = vp + (rt * VERTEX.x + up * VERTEX.y) * s; NORMAL = vec3(0.0, 0.0, 1.0);
}
void fragment() { float a = clamp(1.0 - length(UV - 0.5) * 2.0, 0.0, 1.0); ALBEDO = COLOR.rgb; ALPHA = (streak ? pow(a, 0.7) : a * a) * fade; }
