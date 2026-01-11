extends Area2D

@export var speed: float = 400.0
@export var damage: float = 15.0


func _ready():
	# Colleghiamo i segnali via codice così ignoriamo l'errore dell'editor
#	body_entered.connect(_on_body_entered)

	# Cerchiamo il notifier per l'uscita dallo schermo
	var notifier = get_node_or_null("VisibleOnScreenNotifier2D")
	if notifier:
		notifier.screen_exited.connect(_on_visible_on_screen_notifier_2d_screen_exited)


func _physics_process(delta: float) -> void:
	position += Vector2.from_angle(rotation) * speed * delta


func _on_body_entered(body: Node2D) -> void:
	if body.is_in_group("player"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		queue_free()
	elif not body.is_in_group("enemies"):
		# Se tocca un muro o altro
		queue_free()


func _on_visible_on_screen_notifier_2d_screen_exited() -> void:
	queue_free()
