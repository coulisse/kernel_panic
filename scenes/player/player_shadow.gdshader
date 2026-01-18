shader_type canvas_item;

uniform float opacity : hint_range(0.0, 1.0) = 0.35;
uniform float edge_softness : hint_range(0.0, 1.0) = 0.2;

void fragment() {
    // Use the sprite alpha as mask, soften edges slightly, tint black.
    float a = texture(TEXTURE, UV).a;
    a = smoothstep(0.0, edge_softness, a);
    COLOR = vec4(0.0, 0.0, 0.0, a * opacity);
}
