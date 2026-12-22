shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 col : source_color = vec3(1.0, 0.3, 0.6);
uniform vec3 player_pos;
uniform float power = 1.0;
varying vec3 w;
float hex(vec2 p) { p.x *= 1.1547; p.y += mod(floor(p.x), 2.0) * 0.5; p = abs(fract(p) - 0.5); return abs(max(p.x * 1.5 + p.y, p.y * 2.0) - 1.0); }
void vertex() { w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = atan(w.x - NODE_POSITION_WORLD.x, w.z - NODE_POSITION_WORLD.z);
	vec2 u = vec2(a * 22.0, w.y * 0.8);
	float line = 1.0 - smoothstep(0.03, 0.10, hex(u));
	float near = smoothstep(11.0, 1.0, distance(w, player_pos));
	float base_ = smoothstep(3.0, 0.0, abs(w.y - NODE_POSITION_WORLD.y - 0.2)) * 0.35;
	float scan = 0.5 + 0.5 * sin(w.y * 2.0 - TIME * 4.0);
	ALBEDO = col * 2.0; ALPHA = clamp((line * (near + base_ * scan) + near * 0.12 + base_ * 0.25) * power, 0.0, 1.0);
}
