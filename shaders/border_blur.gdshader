shader_type canvas_item;

void fragment() {
	// Semplice rettangolo nero opaco
	// La sfocatura verrà applicata tramite modulate nel codice GDScript
	COLOR = vec4(0.0, 0.0, 0.0, 1.0);
}
