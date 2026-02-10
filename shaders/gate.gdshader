shader_type canvas_item;

uniform float speed : hint_range(0.1, 10.0) = 2.0;
uniform float flame_height : hint_range(0.0, 20.0) = 6.0;
uniform float flame_freq : hint_range(1.0, 20.0) = 10.0;
uniform vec4 flame_color : source_color = vec4(0.2, 0.6, 1.0, 1.0);

// Noise 2D (continua, nessuno scalino)
float hash(vec2 p) {
    return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);

    float a = hash(i);
    float b = hash(i + vec2(1.0, 0.0));
    float c = hash(i + vec2(0.0, 1.0));
    float d = hash(i + vec2(1.0, 1.0));

    vec2 u = f * f * (3.0 - 2.0 * f);

    return mix(a, b, u.x) +
           (c - a) * u.y * (1.0 - u.x) +
           (d - b) * u.x * u.y;
}

void fragment() {
    vec4 tex = texture(TEXTURE, UV);
    float mask = tex.r;

    vec4 out_col = vec4(0.0);

    if (mask > 0.01) {

        // Coordinate centrate
        vec2 centered = UV - vec2(0.5);
        float r = length(centered);

        // Angolo continuo tramite sin/cos
        float angle = atan(centered.y, centered.x);
        vec2 angle_uv = vec2(cos(angle), sin(angle));

        // Rumore animato senza discontinuità
        float t = TIME * speed;
        float flame = noise(angle_uv * flame_freq + vec2(t, 0.0));

        // Normale radiale
        vec2 normal = normalize(centered);

        // Offset verso l’esterno
        float pixel = max(TEXTURE_PIXEL_SIZE.x, TEXTURE_PIXEL_SIZE.y);
        vec2 offset = normal * flame * flame_height * pixel;

        // Ricampionamento
        vec4 col = texture(TEXTURE, UV + offset);

        // Colore finale
        out_col.rgb = flame_color.rgb * (0.5 + flame * 1.5);
        out_col.a = col.a;
    }

    COLOR = out_col;
}
