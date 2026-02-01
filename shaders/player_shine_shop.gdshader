shader_type canvas_item;

uniform float shine_speed : hint_range(0.5, 3.0) = 0.7;
uniform float shine_intensity : hint_range(0.0, 1.0) = 0.3;
uniform float shine_width : hint_range(0.05, 0.3) = 0.05;

void fragment() {
    vec4 original = texture(TEXTURE, UV);
    
    // Animazione shine che si muove periodicamente (ciclo più lungo per evitare duplicazioni)
    float time_cycle = mod(TIME * shine_speed, 3.0);
    
    // Shine appare solo durante la prima parte del ciclo (evita ripetizioni)
    float shine_visible = smoothstep(2.5, 0.0, time_cycle) * smoothstep(0.0, 0.2, time_cycle);
    
    // Posizione shine sul lato sinistro, scorre verticalmente dall'alto in basso
    vec2 shine_pos = vec2(0.17, time_cycle / 3.0 - 0.2);
    
    // Distanza dal centro dello shine
    float shine_dist = length(UV - shine_pos);
    
    // Crea il riflesso con softness ai bordi
    float shine = smoothstep(shine_width, shine_width - 0.06, shine_dist);
    shine *= shine_visible;
    
    // Applica shine solo dove c'è alpha (lo sprite)
    shine *= original.a;
    
    // Mix shine bianco luminoso con l'originale
    vec3 result = mix(original.rgb, vec3(1.0), shine * shine_intensity);
    
    COLOR = vec4(result, original.a);
}