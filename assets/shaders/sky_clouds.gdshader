shader_type sky;
render_mode use_half_res_pass;
// Cielo de día con nubes (Trost). Estático (sin TIME) para que Godot no tenga que
// recalcular la luz del cielo cada frame. Barato: un fbm 2D
// proyectado sobre la bóveda, sin volumetría.

uniform vec3 top_color : source_color = vec3(0.22, 0.42, 0.72);
uniform vec3 horizon_color : source_color = vec3(0.72, 0.8, 0.88);
uniform vec3 ground_color : source_color = vec3(0.42, 0.45, 0.42);
uniform vec3 cloud_color : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 cloud_shadow : source_color = vec3(0.62, 0.66, 0.74);
uniform float cloud_cover : hint_range(0.0, 1.0) = 0.48;
uniform float cloud_offset = 0.0;
uniform float sun_size = 0.03;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), u.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), u.x), u.y);
}
float fbm(vec2 p) {
	float v = 0.0, a = 0.5;
	for (int i = 0; i < 5; i++) { v += a * noise(p); p *= 2.03; a *= 0.5; }
	return v;
}

void sky() {
	vec3 d = EYEDIR;
	// Las nubes (lo caro) se calculan a media resolución y se reutilizan.
	if (!AT_HALF_RES_PASS && !AT_CUBEMAP_PASS) {
		vec3 sd0 = LIGHT0_DIRECTION;
		float s0 = dot(d, sd0);
		COLOR = HALF_RES_COLOR.rgb + vec3(1.0, 0.92, 0.78) * smoothstep(1.0 - sun_size * 0.02, 1.0, s0) * 6.0;
	} else {
	float h = d.y;
	vec3 col = mix(horizon_color, top_color, smoothstep(0.0, 0.55, h));
	col = mix(col, ground_color, smoothstep(0.0, -0.12, h));
	if (h > 0.0) {
		vec2 uv = d.xz / (h + 0.12) * 1.6 + vec2(cloud_offset, cloud_offset * 0.4);
		float n = fbm(uv);
		float c = smoothstep(1.0 - cloud_cover, 1.0 - cloud_cover + 0.28, n);
		float shade = fbm(uv * 1.7 + 3.0);
		vec3 cc = mix(cloud_shadow, cloud_color, smoothstep(0.3, 0.75, shade));
		c *= smoothstep(0.0, 0.12, h);
		col = mix(col, cc, c * 0.92);
	}
	// Sol.
	vec3 sd = LIGHT0_DIRECTION;
	float sun = dot(d, sd);
	col += vec3(1.0, 0.85, 0.6) * pow(max(sun, 0.0), 64.0) * 0.35;
	COLOR = col;
	}
}
