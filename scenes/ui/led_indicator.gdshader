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
    COLOR = vec4(col, 1.0);
}