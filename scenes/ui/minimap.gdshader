shader_type canvas_item;

void fragment() {
    vec2 center = vec2(0.5, 0.5);
    float dist = distance(UV, center);
    
    // 1. Maschera di dissolvenza (bordi morbidi)
    float mask = smoothstep(0.5, 0.2, dist); 
    
    // 2. Lettura pixel
    vec4 pixel = texture(TEXTURE, UV);
    float size = 0.002;
    vec4 p_blur = (texture(TEXTURE, UV + vec2(size)) + texture(TEXTURE, UV - vec2(size))) / 2.0;
    
    // 3. Logica Colori
    vec3 final_color;
    float blur_br = (p_blur.r + p_blur.g + p_blur.b) / 3.0;

    // Rilevamento GIOCATORE (Se l'icona è impostata su Bianco Puro nell'Inspector)
    if (pixel.r > 0.9 && pixel.g > 0.9 && pixel.b > 0.9) {
        float pulse = (sin(TIME * 7.0) * 0.3) + 0.7; // Pulsazione leggera
        final_color = vec3(1.0, 1.0, 1.0) * pulse; // Bianco pulsante
    } 
    // Rilevamento NEMICI (Se l'icona è impostata su Giallo nell'Inspector)
    else if (pixel.r > 0.9 && pixel.g > 0.9 && pixel.b < 0.2) {
        final_color = vec3(1.0, 1.0, 0.0); // Giallo fisso
    } 
    // MURI e SFONDO
    else {
        float final_br = clamp(blur_br, 0.0, 0.4);
        final_color = vec3(0.0, final_br, 0.0); // Verde radar
    }
    
    COLOR = vec4(final_color * mask, mask);
}