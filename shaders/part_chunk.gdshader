shader_type spatial;
// Browser confetti: tumbling boxes, same data layout as part_glow.
render_mode unshaded, cull_back, shadows_disabled, skip_vertex_transform;
global uniform vec3 g_sun;
global uniform vec3 g_top;
uniform float now = 0.0;
varying float lit;
void vertex() {
	vec3 v0 = MODEL_MATRIX[0].xyz; vec4 q = INSTANCE_CUSTOM; float n = MODEL_MATRIX[1].y;
	float t = now - MODEL_MATRIX[1].x; float k = t / max(q.y, 0.01); float dg = max(q.w, 0.01);
	vec3 g = vec3(0.0, q.z / dg, 0.0); vec3 p = MODEL_MATRIX[3].xyz + (v0 + g) * (1.0 - exp(-dg * t)) / dg - g * t;
	float s = (k >= 0.0 && k < 1.0) ? q.x * (1.0 - k * k) : 0.0; float a = t * (4.0 + mod(n * 1.7, 9.0)) + n;
	vec3 ax = normalize(vec3(sin(n), cos(n * 1.3), sin(n * 2.1) + 0.01)); float c = cos(a); float sn = sin(a);
	vec3 o = VERTEX * c + cross(ax, VERTEX) * sn + ax * dot(ax, VERTEX) * (1.0 - c); vec3 nn = NORMAL * c + cross(ax, NORMAL) * sn + ax * dot(ax, NORMAL) * (1.0 - c);
	VERTEX = (VIEW_MATRIX * vec4(p + o * s, 1.0)).xyz; NORMAL = vec3(0.0, 0.0, 1.0); lit = max(dot(nn, vec3(0.344965, 0.751280, 0.562651)), 0.0);
}
void fragment() { ALBEDO = COLOR.rgb * (0.35 + g_top * 0.6 + g_sun * lit); }
