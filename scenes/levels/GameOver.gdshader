shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float scan_line_count : hint_range(0, 1080) = 400.0;

// Funzione per generare rumore casuale
float noise(vec2 p) {
	return fract(sin(dot(p, vec2(12.7, 7.8))) * 437.5);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	float time = TIME;
	
	// 1. Distorsione Glitch Orizzontale
	float glitch_noise = noise(vec2(floor(uv.y * 20.0), time));
	if (glitch_noise > 0.98) {
		uv.x += noise(vec2(time)) * 0.02;
	}
	
	// 2. Aberrazione Cromatica (separazione colori)
	float r = texture(SCREEN_TEXTURE, uv + vec2(0.002, 0.0)).r;
	float g = texture(SCREEN_TEXTURE, uv).g;
	float b = texture(SCREEN_TEXTURE, uv - vec2(0.002, 0.0)).b;
	
	vec3 color = vec3(r, g, b);
	
	// 3. Linee di Scansione (Scanlines)
	float s_line = sin(uv.y * scan_line_count * 3.1415);
	s_line = (s_line * 0.5 + 0.5) * 0.1;
	color -= s_line;
	
	// 4. Sfarfallio casuale (Flicker)
	float flicker = noise(vec2(time)) * 0.05;
	color += flicker;
	
	COLOR = vec4(color, 1.0);
}