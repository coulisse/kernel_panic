shader_type canvas_item;

// axis: 0 -> use UV.x, 1 -> use UV.y
uniform int axis = 1;
// invert: if true, reverses the fade direction
uniform bool invert = false;
// softness controls the smoothness of the fade (1.0 = linear)
uniform float softness : hint_range(0.1, 4.0, 0.1) = 1.0;

void fragment() {
	float t = (axis == 0) ? UV.x : UV.y;
	if (invert) {
		t = 1.0 - t;
	}
	// Smooth fade from transparent (t=0) to black (t=1)
	t = clamp(pow(t, softness), 0.0, 1.0);
	COLOR = vec4(0.0, 0.0, 0.0, t);
}
