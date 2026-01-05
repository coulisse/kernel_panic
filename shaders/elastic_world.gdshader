shader_type canvas_item;

uniform vec2 hit_pos;
uniform float force;
uniform float radius;

void vertex() {
	float dist = distance(VERTEX, hit_pos);
	if (dist < radius) {
		float falloff = 0.9 - (dist / radius);
		VERTEX += normalize(VERTEX - hit_pos) * force * (falloff * falloff);
	}
}