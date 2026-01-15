shader_type canvas_item;

// Shader CGA Palette 1 (Black, Cyan, Magenta, White)
// Trasforma tutto in grafica retro CGA con effetto pixeloso

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float pixel_size : hint_range(1.0, 32.0) = 4.0;
uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.8;
uniform float scanline_spacing : hint_range(1.0, 10.0) = 2.0;
uniform float phosphor_glow : hint_range(0.0, 2.0) = 0.8;

// Palette CGA 1
const vec3 CGA_BLACK = vec3(0.0, 0.0, 0.0);
const vec3 CGA_CYAN = vec3(0.0, 1.0, 1.0);
const vec3 CGA_MAGENTA = vec3(1.0, 0.0, 1.0);
const vec3 CGA_WHITE = vec3(1.0, 1.0, 1.0);

vec3 rgb2hsv(vec3 c) {
	vec4 K = vec4(0.0, -1.0 / 3.0, 2.0 / 3.0, -1.0);
	vec4 p = mix(vec4(c.bg, K.wz), vec4(c.gb, K.xy), step(c.b, c.g));
	vec4 q = mix(vec4(p.xyw, c.r), vec4(c.r, p.yzx), step(p.x, c.r));
	float d = q.x - min(q.w, q.y);
	float e = 1.0e-10;
	return vec3(abs(q.z + (q.w - q.y) / (6.0 * d + e)), d / (q.x + e), q.x);
}

vec3 quantize_cga(vec3 color) {
	// Converti a luminanza per preservare luminosità
	float lum = dot(color, vec3(0.299, 0.587, 0.114));
	
	// Palette CGA 1: Black, Cyan, Magenta, White
	if (lum < 0.3) return CGA_BLACK;
	if (lum > 0.7) return CGA_WHITE;
	
	vec3 hsv = rgb2hsv(color);
	float hue = hsv.x;
	
	float dist_cyan = abs(hue - 0.5);
	float dist_magenta = abs(hue - 0.833);
	if (dist_magenta > 0.5) dist_magenta = 1.0 - dist_magenta;
	
	if (dist_cyan < dist_magenta) return CGA_CYAN;
	return CGA_MAGENTA;
}

void fragment() {
	vec4 pixel_color = texture(SCREEN_TEXTURE, SCREEN_UV);
	
	// Se il pixel è molto scuro (nero dei bordi), mantienilo
	float brightness = dot(pixel_color.rgb, vec3(0.299, 0.587, 0.114));
	vec3 final_color;
	
	if (brightness < 0.05) {
		final_color = vec3(0.0, 0.0, 0.0);
	} else {
		// Quantizza a palette CGA
		final_color = quantize_cga(pixel_color.rgb);
	}
	
	// Effetto scanline interlacciato anni 80 - CRT effect
	float y = mod(FRAGCOORD.y, scanline_spacing * 2.0);
	float scanline;
	
	// Scanline primaria (scura)
	if (y < scanline_spacing) {
		scanline = step(scanline_spacing * 0.4, y);
	} else {
		// Scanline secondaria interlacciata (ancora più scura)
		scanline = step(scanline_spacing * 0.9, mod(y, scanline_spacing));
	}
	
	final_color = mix(final_color, vec3(0.0), (1.0 - scanline) * scanline_intensity);
	
	// Phosphor glow - effetto alone colorato attorno ai pixel chiari
	// Crea un alone che respira attorno ai pixel luminosi
	vec2 frag_pos = mod(FRAGCOORD.xy, 3.0);
	float glow_dist = distance(frag_pos, vec2(1.5));
	float glow_factor = exp(-glow_dist * glow_dist * 0.5);
	
	// Applica glow solo ai pixel luminosi (cyan, magenta, white)
	if (brightness > 0.2) {
		// Amplifica il colore con il glow
		final_color = final_color + final_color * glow_factor * phosphor_glow;
		final_color = clamp(final_color, 0.0, 1.0);
	}
	
	COLOR = vec4(final_color, 1.0);
}

