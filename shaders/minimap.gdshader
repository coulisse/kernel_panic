shader_type canvas_item;

void fragment() {
    vec2 center = vec2(0.5, 0.5);
    float dist = distance(UV, center);
    
    // 1. Maschera di dissolvenza (bordi leggermente più netti)
    float mask = smoothstep(0.5, 0.22, dist); 
    
    // 2. Lettura pixel
    vec4 pixel = texture(TEXTURE, UV);
    float size = 0.0015; // Meno blur per più nitidezza
    vec4 p_blur = (texture(TEXTURE, UV + vec2(size)) + texture(TEXTURE, UV - vec2(size))) / 2.0;
    
    // 3. Logica Colori con Contrasto Elevato
    vec3 final_color;
    // Calcolo luminosità base schiarita
    float blur_br = (p_blur.r + p_blur.g + p_blur.b) / 3.0;
    blur_br = pow(blur_br, 0.7); // Schiarisce i toni medi e scuri

    // Rilevamento GIOCATORE (Bianco)
    if (pixel.r > 0.8 && pixel.g > 0.8 && pixel.b > 0.8) {
        // Bianco ultra-brillante con pulsazione marcata
        float pulse = (sin(TIME * 8.0) * 0.4) + 1.2; 
        final_color = vec3(1.0, 1.0, 1.0) * pulse; 
    } 
    // Rilevamento NEMICI (Giallo)
    else if (pixel.r > 0.8 && pixel.g > 0.8 && pixel.b < 0.3) {
        // Giallo saturo e luminoso
        final_color = vec3(1.2, 1.2, 0.0); 
    } 
    // MURI e SFONDO (Verde Radar Schiarito)
    else {
        // Contrasto aumentato sul verde: scuri più profondi, chiari più accesi
        float final_br = clamp(blur_br * 1.5, 0.0, 0.7); 
        final_color = vec3(0.0, final_br, 0.0); 
    }
    
    // Output finale
    COLOR = vec4(final_color * mask, mask);
}