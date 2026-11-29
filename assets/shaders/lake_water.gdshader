shader_type spatial;

// Agua del lago. Basado en el shader de WaterBox, pero con olas suaves a
// escala de mundo, menos especular (el sol del atardecer lo quemaba) y un
// color azul-verdoso que se lee bien con la niebla cálida del mapa.

uniform vec3 water_color : source_color = vec3(0.07, 0.31, 0.42);
uniform vec3 water_deep_color : source_color = vec3(0.02, 0.09, 0.14);
uniform vec3 water_sky_color : source_color = vec3(0.55, 0.72, 0.82);
uniform float wave_speed = 0.4;
// Desplazamiento en espacio local de la malla (la caja se escala en Y).
uniform float wave_strength = 0.02;
uniform float surface_roughness = 0.4;

varying float v_wave;

void vertex() {
	float t = TIME * wave_speed;
	vec2 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	float w = sin(wp.x * 0.35 + t) * 0.5
		+ sin(wp.y * 0.5 - t * 1.3) * 0.3
		+ sin((wp.x + wp.y) * 0.22 + t * 0.7) * 0.2;
	VERTEX.y += w * wave_strength;
	v_wave = w * 0.5 + 0.5;
}

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base = mix(water_deep_color, water_color, 0.4 + v_wave * 0.6);
	vec3 sky = mix(base, water_sky_color, fresnel * 0.55);
	ALBEDO = sky;
	// Un poco de emisión del mismo tono: al atardecer la luz cálida tiñe el
	// agua de marrón y el río se confundía con el barro de la orilla.
	EMISSION = base * 0.35;
	METALLIC = 0.0;
	ROUGHNESS = mix(surface_roughness, 0.12, fresnel);
	SPECULAR = 0.4;
	ALPHA = mix(0.86, 0.97, fresnel);
}
