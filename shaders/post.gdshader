shader_type canvas_item;
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float aberr = 0.0;
uniform float speed = 0.0;
uniform float hurt = 0.0;
uniform float over = 0.0;
uniform float low = 0.0;
uniform float beat = 0.0;
uniform float white = 0.0;
uniform float ripple = 9.0;
float h1(float p) { return fract(sin(p * 127.1) * 43758.5453); }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() {
	vec2 uv = SCREEN_UV; vec2 c = uv - 0.5; float asp = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 ca = c * vec2(asp, 1.0); float r = length(ca);
	if (ripple < 2.0) { float w = smoothstep(0.16, 0.0, abs(r - ripple)); uv -= c / max(r, 0.01) * w * 0.025; }
	vec2 o = c * r * (aberr * 0.05);
	vec3 col = vec3(texture(screen, uv + o).r, texture(screen, uv).g, texture(screen, uv - o).b);
	float a = atan(ca.y, ca.x);
	if (speed > 0.01) {
		float s = floor(a * 28.0); float t = floor(TIME * 24.0);
		float l = step(0.80, h1(s + t * 13.0)) * smoothstep(0.42 + 0.25 * h1(s * 1.7 + t), 1.05, r);
		col = mix(col, vec3(1.0), l * speed * 0.55);
	}
	float vig = smoothstep(0.35, 1.0, r);
	col = mix(col, vec3(dot(col, vec3(0.3, 0.59, 0.11))) * vec3(1.0, 0.93, 0.95), low * 0.6);   // the world loses its colour
	col = mix(col, vec3(1.0, 0.08, 0.25), vig * clamp(hurt, 0.0, 0.85));
	float edge = smoothstep(0.62 - 0.14 * beat - 0.10 * low, 1.02, r);
	col = mix(col, vec3(0.95, 0.02, 0.16), edge * low * (0.62 + 0.33 * beat));
	col = mix(col, hue(a / 6.2831 + TIME * 0.5) , smoothstep(0.55, 1.02, r) * over * 0.75);
	COLOR = vec4(mix(col, vec3(1.0), white), 1.0);
}
