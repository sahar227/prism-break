shader_type sky;
uniform vec3 top : source_color = vec3(0.15, 0.35, 0.95);
uniform vec3 mid : source_color = vec3(1.0, 0.55, 0.75);
uniform vec3 low : source_color = vec3(1.0, 0.85, 0.6);
uniform vec3 cloud : source_color = vec3(1.0, 0.95, 0.98);
uniform float stars = 0.0;
uniform float aurora = 0.0;
uniform vec3 sun_dir = vec3(0.35, 0.28, -0.9);
float h2(vec2 p) { uvec2 q = uvec2(ivec2(p) + 20000); q = q * uvec2(1597334677u, 3812015801u); uint n = (q.x ^ q.y) * 1597334677u; return float(n >> 8u) / 16777216.0; }
float n2(vec2 x) { vec2 i = floor(x); vec2 f = fract(x); f = f*f*(3.0-2.0*f); return mix(mix(h2(i), h2(i+vec2(1,0)), f.x), mix(h2(i+vec2(0,1)), h2(i+vec2(1,1)), f.x), f.y); }
float fbm(vec2 p) { float a = 0.5; float s = 0.0; for (int i = 0; i < 5; i++) { s += a * n2(p); p = p * 2.03 + 17.0; a *= 0.5; } return s; }
vec3 hue(float h) { return clamp(abs(fract(h + vec3(0.0, 0.667, 0.333)) * 6.0 - 3.0) - 1.0, 0.0, 1.0); }
void sky() {
	vec3 d = normalize(EYEDIR); float y = d.y;
	vec3 c = mix(low, mid, smoothstep(-0.02, 0.22, y)); c = mix(c, top, smoothstep(0.12, 0.75, y));
	if (!AT_CUBEMAP_PASS) {
		vec3 sd = normalize(sun_dir); float s = dot(d, sd);
		// graphic striped sun
		float r = acos(clamp(s, -1.0, 1.0));
		float disc = 1.0 - smoothstep(0.17, 0.174, r);
		float band = smoothstep(0.0, 0.004, abs(fract((y - sd.y) * 16.0 + 0.5) - 0.5) - 0.12 - 0.9 * (sd.y - y));
		band = y > sd.y ? 1.0 : band;
		c = mix(c, mix(vec3(1.0, 0.98, 0.85), vec3(1.0, 0.8, 0.55), smoothstep(0.15, -0.15, y - sd.y)) * 1.25, disc * band);
		c += (low * 0.35 + 0.1) * pow(max(s, 0.0), 10.0) * 0.8;
		// ringed planet
		vec3 pd = normalize(vec3(-0.62, 0.42, -0.62)); vec3 px = normalize(cross(pd, vec3(0,1,0))); vec3 py = cross(px, pd);
		vec2 q = vec2(dot(d, px), dot(d, py)) * (dot(d, pd) > 0.0 ? 1.0 : 9.0);
		float pr = length(q); float pm = 1.0 - smoothstep(0.118, 0.12, pr);
		vec3 pcol = mix(mid, top, 0.35 + 0.35 * sin(q.y * 70.0 + q.x * 12.0)) * (0.7 + 2.5 * q.x + 0.35);
		vec2 rq = vec2(q.x * 0.94 + q.y * 0.34, (-q.x * 0.34 + q.y * 0.94) * 3.6); float rr = length(rq);
		float ring = smoothstep(0.15, 0.155, rr) * (1.0 - smoothstep(0.225, 0.23, rr)) * (0.55 + 0.45 * step(0.35, fract(rr * 45.0)));
		bool behind = rq.y > 0.0 && pr < 0.12;
		c = mix(c, pcol, pm * 0.85); if (!behind) c = mix(c, cloud, ring * 0.7);
		// clouds above and a cloud sea below
		if (y > 0.015) {
			vec2 u = d.xz / (y + 0.12) * 1.1; float f = fbm(u + 3.0);
			c = mix(c, cloud, smoothstep(0.52, 0.72, f) * smoothstep(0.015, 0.25, y) * 0.7);
		} else {
			vec2 u = d.xz / (0.03 - y) * 0.45; float f = fbm(u); float f2 = fbm(u + vec2(0.18, 0.1));
			vec3 sea = mix(mix(mid, top, 0.45), cloud, smoothstep(0.3, 0.7, f + (f - f2) * 1.6));
			c = mix(c, sea, smoothstep(0.015, -0.12, y) );
		}
		if (stars > 0.0 && y > 0.0) {
			vec2 u = vec2(atan(d.x, d.z) * 60.0, y * 90.0); vec2 i = floor(u); float hh = h2(i);
			float st = step(0.975, hh) * smoothstep(0.35, 0.0, length(fract(u) - 0.5)); c += st * stars * 1.6;
		}
		if (aurora > 0.0 && y > 0.05) {
			float a = atan(d.x, d.z); float w = fbm(vec2(a * 3.0, 2.0)) * 0.5 + 0.12;
			float k = smoothstep(w, w + 0.02, y) * exp(-(y - w) * 5.0) * (0.55 + 0.45 * n2(vec2(a * 60.0, 1.0)));
			c += hue(a * 0.35 + y * 0.8) * k * aurora;
		}
	} else if (y < 0.0) c = mix(mid, cloud, 0.4);
	COLOR = c;
}
