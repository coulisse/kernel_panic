shader_type canvas_item;

// Shader per bolle bagnate con effetto shine uniforme e sfumato

uniform float shine_intensity: hint_range(0.0, 1.0) = 0.4;
uniform float shine_size: hint_range(0.1, 2.0) = 0.8;
uniform float edge_fade: hint_range(0.0, 1.0) = 0.3;

void fragment() {
	// Ottieni il colore di base dal texture
	vec4 base_color = texture(TEXTURE, UV);
	
	// Se il pixel è trasparente, non applicare l'effetto
	if (base_color.a < 0.1) {
		COLOR = base_color;
		return;
	}
	
	// Calcola la distanza dal centro (UV 0.5, 0.5)
	vec2 center = vec2(0.5, 0.5);
	vec2 to_center = UV - center;
	float dist_from_center = length(to_center);
	
	// Crea un gradiente radiale morbido verso i bordi
	float radial_gradient = smoothstep(0.5, 0.5 - edge_fade, dist_from_center);
	
	// Crea lo shine offset verso alto-sinistra
	vec2 shine_center = center + vec2(-0.25, -0.25);
	vec2 shine_vec = UV - shine_center;
	float shine_dist = length(shine_vec);
	
	// Shine morbido e gaussiano
	float shine = exp(-shine_dist * shine_dist / (shine_size * shine_size)) * shine_intensity;
	
	// Riduci lo shine verso i bordi per effetto naturale
	shine *= smoothstep(0.5, 0.35, dist_from_center);
	
	// Applica lo shine al colore finale
	vec3 shine_color = vec3(1.0);  // Bianco per il riflesso
	vec3 final_color = mix(base_color.rgb, shine_color, shine);
	
	// Applica il gradiente radiale all'alpha per sfumatura uniforme
	float final_alpha = base_color.a * radial_gradient;
	
	COLOR = vec4(final_color, final_alpha);
}
