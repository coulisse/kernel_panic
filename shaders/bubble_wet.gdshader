shader_type canvas_item;

// Shader per bolle bagnate con effetto shine

uniform float shine_intensity: hint_range(0.0, 1.0) = 0.6;
uniform float shine_size: hint_range(0.1, 1.0) = 0.3;
uniform float shine_smoothness: hint_range(0.0, 1.0) = 0.4;
uniform vec2 shine_offset: hint_offset = vec2(-0.3, -0.3);

void fragment() {
	// Ottieni il colore di base dal texture
	vec4 base_color = texture(TEXTURE, UV);
	
	// Se il pixel è trasparente, non applicare l'effetto
	if (base_color.a < 0.1) {
		COLOR = base_color;
		return;
	}
	
	// Calcola la distanza dal centro del poligono (UV è 0.5, 0.5 al centro)
	vec2 center = vec2(0.5, 0.5);
	vec2 uv_offset = UV - center;
	
	// Calcola la distanza dal center
	float dist_from_center = length(uv_offset);
	
	// Crea il punto di shine offset
	vec2 shine_pos = center + shine_offset;
	vec2 shine_vec = UV - shine_pos;
	float dist_from_shine = length(shine_vec);
	
	// Crea un highlight circolare morbido
	float shine = smoothstep(shine_size + shine_smoothness, shine_size - shine_smoothness, dist_from_shine);
	
	// Riduci lo shine verso i bordi (per effetto più naturale)
	shine *= smoothstep(0.55, 0.45, dist_from_center);
	
	// Applica lo shine al colore finale
	vec3 shine_color = vec3(1.0);  // Bianco per il riflesso
	vec3 final_color = mix(base_color.rgb, shine_color, shine * shine_intensity);
	
	COLOR = vec4(final_color, base_color.a);
}
