shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 0.14;
uniform float blur_amount : hint_range(0.0, 0.1) = 0.02;

void fragment() {
    float a = 0.0;
    int samples = 8;
    
    // Sample in a circle pattern for blur
    for (int i = 0; i < samples; i++) {
        float angle = float(i) * 6.28318 / float(samples);
        vec2 offset = vec2(cos(angle), sin(angle)) * blur_amount;
        a += texture(TEXTURE, UV + offset).a;
    }
    a /= float(samples);
    
    // Soften edges
    a = smoothstep(0.1, 0.6, a);
    COLOR = vec4(0.0, 0.0, 0.0, a * opacity);
}
