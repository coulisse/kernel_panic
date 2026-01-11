shader_type canvas_item;

uniform vec3 bg_color : source_color = vec3(0.01, 0.01, 0.03);
uniform float noise_intensity : hint_range(0.0, 1.0) = 0.5;
uniform float scanline_opacity : hint_range(0.0, 1.0) = 0.4;
uniform float boost : hint_range(1.0, 3.0) = 1.5; // Forza la visibilità in gioco

float random(vec2 uv) {
    return fract(sin(dot(uv.xy, vec2(12.9898, 78.233))) * 43758.5453123);
}

void fragment() {
    vec2 uv = UV;
    vec3 color = bg_color;
    
    // Grana digitale con contrasto aumentato
    float n = random(uv + TIME);
    float noise = (n - 0.5) * noise_intensity;
    color += vec3(noise);
    
    // Linee di scansione
    float scanline = sin(uv.y * 1000.0 + TIME * 4.0);
    color -= (scanline * 0.1) * scanline_opacity;
    
    // Vignettatura più "stretta" per far risaltare il centro
    float dist = distance(uv, vec2(0.5));
    color *= smoothstep(1.0, 0.2, dist);
    
    // --- IL FIX PER IL RUNTIME ---
    // Moltiplica il risultato finale per il boost per contrastare lo sfondo scuro
    COLOR = vec4(color * boost, 1.0);
}