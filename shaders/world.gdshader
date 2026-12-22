shader_type spatial;
// White porcelain architecture that holds permanent paint splats, and flips to
// a candy-coloured palette behind expanding "freed" waves. See Fx.paint_tex.
uniform sampler2D paint : filter_nearest, repeat_disable;
uniform sampler2D grid : filter_nearest, repeat_disable;   // which splats touch each 4 m cell, see Fx._grid
uniform vec3 base : source_color = vec3(0.74, 0.75, 0.84);
uniform vec3 pal_a : source_color = vec3(1.0, 0.35, 0.5);
uniform vec3 pal_b : source_color = vec3(1.0, 0.75, 0.3);
uniform vec3 pal_c : source_color = vec3(0.3, 0.8, 1.0);
uniform vec3 trim : source_color = vec3(0.1, 0.9, 1.0);
uniform float trim_energy = 1.25;
uniform float panel = 3.0;
instance uniform vec3 half_size = vec3(0.0);
varying vec3 wpos;
varying vec3 wn;
varying vec3 lpos;
varying vec3 ln;

float h31(vec3 p) { uvec3 q = uvec3(ivec3(p) + 20000) * uvec3(1597334677u, 3812015801u, 2798796415u); uint n = (q.x ^ q.y ^ q.z) * 1597334677u; return float(n >> 8u) / 16777216.0; }
float h21(vec2 p) { return h31(vec3(floor(p * 3.0 + 0.5), 5.0)); }
float n3(vec3 x) {
	vec3 i = floor(x); vec3 f = fract(x); f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(h31(i), h31(i + vec3(1,0,0)), f.x), mix(h31(i + vec3(0,1,0)), h31(i + vec3(1,1,0)), f.x), f.y),
		mix(mix(h31(i + vec3(0,0,1)), h31(i + vec3(1,0,1)), f.x), mix(h31(i + vec3(0,1,1)), h31(i + vec3(1,1,1)), f.x), f.y), f.z);
}
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }

void vertex() {
	lpos = VERTEX; ln = NORMAL;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
	vec3 n = normalize(wn); vec3 an = abs(n);
	bool top = an.y > 0.6;
	vec2 uv = top ? wpos.xz : (an.x > an.z ? wpos.zy : wpos.xy);
	uv /= panel;
	uv.x += 0.5 * mod(floor(uv.y), 2.0);
	vec2 cell = floor(uv); vec2 f = fract(uv);
	float h = h21(cell + (top ? 7.0 : 31.0)); float h2 = h21(cell * 1.7 + 3.1);
	float e = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y)) * panel;
	float aa = length(fwidth(uv)) * panel;
	float fade = clamp(1.0 - aa * 2.0, 0.0, 1.0);
	float groove = (1.0 - smoothstep(0.02, 0.03 + aa, e)) * fade;
	vec3 col = base * (0.93 + 0.07 * h);
	float inset = step(0.8, h2) * smoothstep(0.35, 0.36 + aa, e) * fade;
	col *= 1.0 - 0.09 * inset;
	float rough = 0.42 - 0.12 * h; vec3 emi = vec3(0.0);

	// freed colour waves
	float freed = 0.0; float front = 0.0;
	for (int i = 0; i < 8; i++) {
		vec4 w = texelFetch(paint, ivec2(i, 2), 0);
		if (w.w <= 0.0) continue;
		float d = distance(wpos, w.xyz) - w.w;
		freed = max(freed, smoothstep(0.0, -2.0, d + (h - 0.5) * 5.0));
		float live = texelFetch(paint, ivec2(i + 8, 2), 0).x;
		front = max(front, exp(-abs(d) * 0.45) * live);
	}
	vec3 pal = h < 0.42 ? pal_a : (h < 0.7 ? pal_b : (h < 0.86 ? pal_c : base));
	pal *= 0.9 + 0.2 * h2;
	col = mix(col, pal, freed);
	col *= 1.0 - 0.55 * groove;
	emi += hue(length(wpos.xz) * 0.03) * front * 2.5;

	// edge trim on boxes: keeps platform edges readable at speed
	if (half_size.x > 0.0) {
		vec3 q = half_size - abs(lpos);
		vec3 a = abs(ln);
		float ed = a.y > 0.5 ? min(q.x, q.z) : (a.x > 0.5 ? min(q.y, q.z) : min(q.x, q.y));
		float bev = 1.0 - smoothstep(0.0, 0.06 + aa, ed);
		col = mix(col, vec3(1.0), bev * 0.5);
		if (a.y > 0.5) {
			float ln_ = smoothstep(0.16 - aa, 0.18, ed) * (1.0 - smoothstep(0.26, 0.28 + aa, ed));
			emi += trim * ln_ * trim_energy; col = mix(col, trim, ln_);
		}
	}

	// permanent paint
	float pm = 0.0; vec3 pc = vec3(0.0); float rimk = 0.0;
	int hd = int(texelFetch(grid, ivec2(floor(wpos.xz * 0.25)) & ivec2(63), 0).r + 0.5); int cnt = hd & 255; int off = hd >> 8;
	float wob = cnt > 0 ? (n3(wpos * 1.1) - 0.5) * 1.1 + (n3(wpos * 3.7) - 0.5) * 0.45 : 0.0;
	for (int j = 0; j < cnt; j++) {
		int i = int(texelFetch(grid, ivec2((off + j) & 63, 64 + ((off + j) >> 6)), 0).r + 0.5);
		vec4 s = texelFetch(paint, ivec2(i, 0), 0);
		vec3 dv = wpos - s.xyz;
		float d2 = dot(dv, dv);
		if (s.w <= 0.0 || d2 > s.w * s.w * 2.6) continue;
		float d = sqrt(d2) / s.w + wob * 0.75;
		float k = 1.0 - smoothstep(0.80, 0.80 + 0.04 + aa * 0.5 / s.w, d);
		if (k > 0.0) { pc = mix(pc, texelFetch(paint, ivec2(i, 1), 0).rgb, k); pm = max(pm, k); rimk = mix(rimk, smoothstep(0.62, 0.8, d), k); }
	}
	if (pm > 0.0) {
		col = mix(col, pc * pc * 0.35 + pc * 0.6, pm);
		emi = mix(emi, pc * (0.10 + 0.22 * rimk), pm);
		rough = mix(rough, 0.12, pm);
		vec3 g = vec3(n3(wpos * 2.3 + 5.0) - 0.5, 0.0, n3(wpos * 2.3 + 11.0) - 0.5) * 0.35;
		NORMAL = normalize(NORMAL + (VIEW_MATRIX * vec4(g, 0.0)).xyz * pm);
	}
	ALBEDO = col; ROUGHNESS = rough; EMISSION = emi; SPECULAR = 0.5;
}
