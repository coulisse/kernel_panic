shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float force : hint_range(0.0, 1.0) = 0.2;
uniform float size : hint_range(0.0, 1.0) = 0.0;
uniform float thickness : hint_range(0.0, 0.2) = 0.1;

void fragment() {
    vec2 center = vec2(0.5, 0.5);
    vec2 uv = UV;
    float dist = distance(uv, center);

    // Crea l'anello dell'onda d'urto
    float ring = smoothstep(size, size + thickness, dist) - smoothstep(size - thickness, size, dist);
    ring = abs(ring); // Forza l'anello a essere positivo

    // IMPORTANTE: Maschera circolare per non far vedere i bordi del ColorRect
    float edge_mask = smoothstep(0.5, 0.45, dist);

    // Calcola la direzione della distorsione dal centro
    vec2 direction = normalize(uv - center);

    // Applica la distorsione solo dove c'è l'anello E dentro il cerchio massimo
    vec2 distortion = direction * force * ring * edge_mask;

    // Campiona lo schermo con lo spostamento
    COLOR = texture(SCREEN_TEXTURE, SCREEN_UV - distortion);

    // Opzionale: decommenta la riga sotto per vedere i bordi neri del cerchio (debug)
    // COLOR.a *= edge_mask;
}