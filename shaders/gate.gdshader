shader_type canvas_item;

// Velocità aumentata per uno shmup
uniform float speed : hint_range(0.0, 5.0) = 1.5;
uniform float swirl_strength : hint_range(0.0, 20.0) = 8.0;
uniform vec3 color_inner : source_color = vec3(0.5, 0.2, 1.0); // Viola interdimensionale
uniform vec3 color_outer : source_color = vec3(0.1, 0.0, 0.2);
uniform vec3 color_edge : source_color = vec3(0.0, 0.8, 1.0);  // Bagliore esterno azzurro
uniform float pulse_speed : hint_range(0.0, 10.0) = 3.0;

float hash(vec2 p) {
    return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453);
}

void fragment() {
    float time = TIME * speed;

    // Centra le coordinate UV
    vec2 uv = (UV - 0.5) * 2.0;

    // Pulsazione del raggio
    float pulse = 0.9 + 0.1 * sin(TIME * pulse_speed);
    uv /= pulse;

    float r = length(uv);
    float angle = atan(uv.y, uv.x);

    // Rumore per i bordi frastagliati
    float n = hash(vec2(angle * 5.0, time * 0.1));

    // Effetto vortice (swirl) accelerato
    float swirl = angle + (r * swirl_strength) - time;

    // Onde concentriche che collassano verso il centro
    float waves = sin(r * 10.0 - time * 2.0);
    float spiral = sin(swirl * 4.0);

    // Combinazione di intensità
    float intensity = smoothstep(1.0, 0.2, r) * (0.6 + 0.4 * spiral);
    intensity *= (0.8 + 0.2 * waves);

    // Maschera del portale con bordi irregolari
    float border_noise = n * 0.1;
    float mask = smoothstep(1.0, 0.8 - border_noise, r);

    // Composizione colore
    vec3 col = mix(color_outer, color_inner, intensity);

    // Aggiunta di un nucleo bianco/luminoso al centro
    float core = smoothstep(0.25, 0.0, r);
    col = mix(col, vec3(1.0), core);

    // Bagliore sui bordi (Edge Glow)
    float edge = smoothstep(0.7, 1.0, r) * mask;
    col += color_edge * edge * 1.5;

    // Alpha finale
    COLOR = vec4(col, mask);
}