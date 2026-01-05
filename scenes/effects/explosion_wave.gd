extends ColorRect

func _ready():
	# Centriamo il ColorRect rispetto alla posizione di spawn
	position -= size / 2
	
	var mat = material as ShaderMaterial
	var tween = create_tween()
	
	# Animiamo la dimensione dell'onda (size) da 0 a 1
	tween.tween_property(mat, "shader_parameter/size", 1.0, 0.6).from(0.0)
	# Facciamo sparire la forza (force) gradualmente
	tween.parallel().tween_property(mat, "shader_parameter/force", 0.0, 0.4).from(0.2)
	
	# Distruggi il nodo alla fine
	await tween.finished
	queue_free()
