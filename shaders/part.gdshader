shader_type particles;
// Driven by GPUParticles3D.emit_particle. CUSTOM = size, life, gravity, drag.
void start() { USERDATA1 = vec4(0.0); if (RESTART_CUSTOM) CUSTOM = vec4(0.1, 0.5, 0.0, 0.0); }
void process() {
	USERDATA1.x += DELTA; float k = USERDATA1.x / max(CUSTOM.y, 0.01);
	if (k >= 1.0) ACTIVE = false;
	VELOCITY.y -= CUSTOM.z * DELTA; VELOCITY *= exp(-CUSTOM.w * DELTA);
	float s = CUSTOM.x * (1.0 - k * k); float n = float(NUMBER); float a = USERDATA1.x * (4.0 + mod(n * 1.7, 9.0)) + n;
	vec3 ax = normalize(vec3(sin(n), cos(n * 1.3), sin(n * 2.1) + 0.01)); float cs = cos(a); float sn = sin(a); float ic = 1.0 - cs;
	mat3 m = mat3(vec3(ic*ax.x*ax.x+cs, ic*ax.x*ax.y+ax.z*sn, ic*ax.z*ax.x-ax.y*sn), vec3(ic*ax.x*ax.y-ax.z*sn, ic*ax.y*ax.y+cs, ic*ax.y*ax.z+ax.x*sn), vec3(ic*ax.z*ax.x+ax.y*sn, ic*ax.y*ax.z-ax.x*sn, ic*ax.z*ax.z+cs));
	TRANSFORM[0].xyz = m[0] * s; TRANSFORM[1].xyz = m[1] * s; TRANSFORM[2].xyz = m[2] * s;
	COLOR.a = 1.0 - k;
}
