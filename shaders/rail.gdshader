shader_type spatial;
render_mode unshaded, shadows_disabled;
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void fragment() { float c = UV.y; ALBEDO = mix(vec3(1.0), hue(c * 0.02 - TIME * 0.4), 0.75) * (1.2 + step(0.7, fract(c * 0.25 - TIME * 3.0)) * 1.8); }
