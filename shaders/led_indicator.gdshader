shader_type canvas_item;

uniform vec4 led_color : source_color = vec4(0.2, 0.8, 0.2, 1.0);
uniform float glow_strength : hint_range(0.0, 2.0) = 1.0;
uniform float softness : hint_range(0.0, 1.0) = 0.6;

void fragment() {
    // Normalized coordinates within the rect
    vec2 uv = UV;
    // Distance from center, scaled to rect size
    float dx = abs(uv.x - 0.5);
    float dy = abs(uv.y - 0.5);
    // Rect distance metric (Chebyshev) to approximate rectangular falloff
    float d = max(dx, dy);
    // Core brightness towards the center
    float core = smoothstep(0.5, 0.0, d);
    // Edge glow near the borders
    float edge = smoothstep(0.6, 0.45, d) * glow_strength;
    float intensity = clamp(core + edge * 0.5, 0.0, 1.0);

    // Softer transition
    intensity = mix(intensity, intensity * intensity, softness);

    vec3 off_color = vec3(0.15, 0.15, 0.15);
    vec3 col = mix(off_color, led_color.rgb, intensity);

    // Draw a small white square (2x2 px in UV space) in the top-left, but shifted 2px down and right
    // For a 16x16 LED, 2px = 0.125 in UV. Original: [0.08, 0.20], shifted: [0.205, 0.325]
    // Show white square only if led is not off (not gray)
    bool led_is_on = length(led_color.rgb - vec3(0.2, 0.2, 0.2)) > 0.05;
    if (led_is_on && uv.x > 0.205 && uv.x < 0.325 && uv.y > 0.205 && uv.y < 0.325) {
        col = vec3(1.0, 1.0, 1.0);
    }
    COLOR = vec4(col, 1.0);
}