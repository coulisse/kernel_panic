class_name BouncingShaderEffects

var world_material: ShaderMaterial
var tween_manager: Node  # Riferimento per creare tween


func _init(p_world_material: ShaderMaterial, p_tween_manager: Node):
	world_material = p_world_material
	tween_manager = p_tween_manager
	initialize()


func initialize():
	if world_material:
		# Parametri iniziali per evitare distorsioni all'avvio
		world_material.set_shader_parameter("hit_pos", Vector2(-1000, -1000))
		world_material.set_shader_parameter("force", 0.0)
		world_material.set_shader_parameter("radius", 130.0)


func apply_elastic_impact(impact_pos: Vector2, impact_force: float):
	if not world_material:
		return

	world_material.set_shader_parameter("hit_pos", impact_pos)

	# --- MODIFICHE PER RENDERLO MENO ELASTICO ---

	# 1. Usiamo TRANS_SINE o TRANS_QUAD al posto di TRANS_ELASTIC.
	# Questo elimina il molleggio (vibrazione avanti e indietro).
	var tween = tween_manager.create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Riduciamo il moltiplicatore della forza (da 0.5 a 0.2 o 0.3)
	var p = clamp(impact_force * 0.2, 0.0, 50.0)

	# 3. Accorciamo la durata (da 0.6 a 0.2 o 0.3 secondi).
	# Più è basso il numero, più l'impatto sembra rigido e veloce.
	tween.tween_method(func(v): world_material.set_shader_parameter("force", v), p, 0.0, 0.25)
