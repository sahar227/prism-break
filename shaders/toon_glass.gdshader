shader_type spatial;
// Browser stand-in for the standard lit material: sun, sky fill, highlight and rim worked out here, so it compiles and draws quickly.
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;
global uniform vec3 g_sun;
global uniform vec3 g_top;
global uniform vec3 g_low;
uniform vec4 albedo : source_color = vec4(1.0);
uniform vec4 emi : source_color = vec4(0.0);
uniform float emi_e = 1.0;
uniform float metal = 0.0;
uniform float rough = 0.5;
uniform float rim = 0.0;
uniform bool view = false;      // first-person guns: own field of view, squeezed towards the camera so they never clip into walls
varying vec3 wn;
varying vec3 wp;
void vertex() {
	wn = MODEL_NORMAL_MATRIX * NORMAL; wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	POSITION = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0));
	if (view) {
		mat4 p = PROJECTION_MATRIX; float asp = p[1][1] / p[0][0]; float f = 1.482561; p[1][1] = f * sign(p[1][1]); p[0][0] = f / abs(asp);
		POSITION = p * vec4((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz * 0.35, 1.0);
	}
}
void fragment() {
	vec3 n = normalize(wn) * (FRONT_FACING ? 1.0 : -1.0); vec3 v = normalize(CAMERA_POSITION_WORLD - wp); vec3 l = vec3(0.344965, 0.751280, 0.562651);
	float nl = max(dot(n, l), 0.0); vec3 sky = mix(g_low, g_top, smoothstep(-0.8, 0.8, n.y)); sky = mix(sky, vec3(dot(sky, vec3(0.25, 0.6, 0.15))), 0.7); vec3 r = reflect(-v, n);
	vec3 env = mix(g_low, g_top, smoothstep(-0.3, 0.6, r.y)); float fr = pow(1.0 - max(dot(n, v), 0.0), 4.0);
	float pw = exp2(10.0 * (1.0 - rough) + 1.0); float sp = pow(max(dot(n, normalize(l + v)), 0.0), pw) * (pw + 8.0) * 0.02;
	vec3 f0 = mix(vec3(0.06), albedo.rgb, metal);
	vec3 c = albedo.rgb * (1.0 - metal) * (sky * 1.25 + 0.12 + g_sun * nl) + (f0 + (1.0 - rough) * 0.35 * fr) * env + f0 * sp * g_sun * nl * 3.0;
	c += rim * (fr + 0.10) * (g_top + g_sun * 0.25) + emi.rgb * emi_e; ALBEDO = c; ALPHA = clamp(albedo.a + fr * 0.4, 0.0, 1.0);
}
