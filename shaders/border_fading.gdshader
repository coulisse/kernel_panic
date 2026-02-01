shader_type canvas_item;

// Quale bordo è questo? 0=top, 1=bottom, 2=left, 3=right
uniform int border_type : hint_range(0, 3) = 0;
uniform float exponent : hint_range(0.1, 5.0) = 2.0;
uniform float star_speed : hint_range(0.1, 5.0) = 0.2;
uniform float star_density : hint_range(0.01, 0.5) = 0.14;
uniform float star_size_px : hint_range(0.5, 5.0) = 0.8;
uniform vec4 color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

// Hash function per generare valori casuali da coordinate
float hash(vec2 p) {
	return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

float star_field(vec2 uv, float time) {
	float stars = 0.0;
	
	// Animazione delle stelle
	float offset = mod(time * star_speed, 1.0);
	
	// Modifica UV in base alla direzione del bordo
	vec2 animated_uv = uv;
	if (border_type == 0) {
		// TOP: stelle si muovono verso il basso
		animated_uv.y = mod(animated_uv.y + offset, 1.0);
	} else if (border_type == 1) {
		// BOTTOM: stelle si muovono verso l'alto
		animated_uv.y = mod(animated_uv.y - offset, 1.0);
	} else if (border_type == 2) {
		// LEFT: stelle si muovono verso destra
		animated_uv.x = mod(animated_uv.x + offset, 1.0);
	} else if (border_type == 3) {
		// RIGHT: stelle si muovono verso sinistra
		animated_uv.x = mod(animated_uv.x - offset, 1.0);
	} else if (border_type == 4) {
		// TopLeft: stelle si muovono radialmente verso (1, 1)
		vec2 corner = vec2(1.0, 1.0);
		vec2 dir = normalize(animated_uv - corner);
		animated_uv = corner + dir * mod(distance(animated_uv, corner) - offset, 1.0);
	} else if (border_type == 5) {
		// TopRight: stelle si muovono radialmente verso (0, 1)
		vec2 corner = vec2(0.0, 1.0);
		vec2 dir = normalize(animated_uv - corner);
		animated_uv = corner + dir * mod(distance(animated_uv, corner) - offset, 1.0);
	} else if (border_type == 6) {
		// BottomLeft: stelle si muovono radialmente verso (1, 0)
		vec2 corner = vec2(1.0, 0.0);
		vec2 dir = normalize(animated_uv - corner);
		animated_uv = corner + dir * mod(distance(animated_uv, corner) - offset, 1.0);
	} else {
		// BottomRight: stelle si muovono radialmente verso (0, 0)
		vec2 corner = vec2(0.0, 0.0);
		vec2 dir = normalize(animated_uv - corner);
		animated_uv = corner + dir * mod(distance(animated_uv, corner) - offset, 1.0);
	}
	
	// Scala UV per grid di stelle
	vec2 grid_pos = animated_uv / star_density;
	vec2 cell = floor(grid_pos);
	vec2 fract_pos = fract(grid_pos);
	
	// Controlla celle circostanti per trovare stelle
	for(int x = -1; x <= 1; x++) {
		for(int y = -1; y <= 1; y++) {
			vec2 neighbor_cell = cell + vec2(float(x), float(y));
			float rand = hash(neighbor_cell);
			
			// Genera una stella in questa cella se random > threshold
			if(rand > 0.7) {
				// Posizione casuale della stella dentro la cella
				vec2 star_local_pos = vec2(
					fract(sin(dot(neighbor_cell, vec2(12.9898, 78.233))) * 43758.5453),
					fract(sin(dot(neighbor_cell, vec2(12.9898 + 1.0, 78.233 + 1.0))) * 43758.5453)
				);
				
				// Posizione della stella nello spazio UV
				vec2 star_pos = (neighbor_cell + star_local_pos) * star_density;
				
				// Distanza dal pixel corrente
				float dist = distance(star_pos, animated_uv);
				
				// Converti star_size_px da pixel a UV space
				// Usa larghezza standard 1280 per 16:9
				float star_size_uv = star_size_px / 1280.0;
				
				// Crea la stella come un cerchio morbido
				stars += smoothstep(star_size_uv * 2.0, 0.0, dist);
			}
		}
	}
	
	return stars;
}

void fragment() {
	float dist_from_border;
	
	if (border_type == 0) {
		// TOP: distanza dal bordo superiore (UV.y=1 è esterno, UV.y=0 è interno)
		dist_from_border = 1.0 - UV.y;
	} else if (border_type == 1) {
		// BOTTOM: distanza dal bordo inferiore (UV.y=0 è interno, UV.y=1 è esterno)
		dist_from_border = UV.y;
	} else if (border_type == 2) {
		// LEFT: distanza dal bordo sinistro (UV.x=1 è esterno, UV.x=0 è interno)
		dist_from_border = 1.0 - UV.x;
	} else if (border_type == 3) {
		// RIGHT: distanza dal bordo destro (UV.x=0 è interno, UV.x=1 è esterno)
		dist_from_border = UV.x;
	} else if (border_type == 4) {
		// TopLeft: vertice in basso a destra (1, 1)
		vec2 corner = vec2(1.0, 1.0);
		float dist_to_corner = distance(UV, corner);
		dist_from_border = dist_to_corner;
	} else if (border_type == 5) {
		// TopRight: vertice in basso a sinistra (0, 1)
		vec2 corner = vec2(0.0, 1.0);
		float dist_to_corner = distance(UV, corner);
		dist_from_border = dist_to_corner;
	} else if (border_type == 6) {
		// BottomLeft: vertice in alto a destra (1, 0)
		vec2 corner = vec2(1.0, 0.0);
		float dist_to_corner = distance(UV, corner);
		dist_from_border = dist_to_corner;
	} else {
		// BottomRight: vertice in alto a sinistra (0, 0)
		vec2 corner = vec2(0.0, 0.0);
		float dist_to_corner = distance(UV, corner);
		dist_from_border = dist_to_corner;
	}
	
	// Applica l'esponente: con exponent < 1, il valore cresce più velocemente
	// Così il bordo (dist=1) è opaco, l'interno (dist=0) è trasparente
	float final_alpha = pow(dist_from_border, exponent);
	
	// Normalizza UV per aspect ratio (stelle rotonde)
	// Usa aspect ratio da 16:9 standard
	float aspect_ratio = 16.0 / 9.0;
	vec2 normalized_uv = vec2(UV.x * aspect_ratio, UV.y);
	
	// Aggiungi le stelle che si muovono verso l'esterno
	float stars = star_field(normalized_uv, TIME);
	vec4 star_color = vec4(1.0, 1.0, 1.0, stars * 1.5);
	
	// Blend stelle con il colore di fondo, visibili solo verso il bordo
	vec4 result = mix(vec4(color.rgb, final_alpha), star_color, stars * (1.0 - dist_from_border) * 0.7);
	
	COLOR = result;
}