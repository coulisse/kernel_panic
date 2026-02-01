extends Area2D

@export var speed = 800.0  # <--- Aggiungi @export qui
@export var damage = 10.0  # Danno base del proiettile
var direction = Vector2.RIGHT  # Direzione di default


func _ready():
# Facciamo partire l'animazione
	if has_node("AnimatedSprite2D"):
		$AnimatedSprite2D.play("default")

	# Autodistruzione
	await get_tree().create_timer(2.0).timeout
	queue_free()


func _physics_process(delta):
# Calcoliamo la direzione basandoci sulla rotazione ATTUALE ogni frame
	# Oppure usiamo Vector2.RIGHT ruotato
	direction = Vector2.RIGHT.rotated(rotation)
	position += direction * speed * delta

	# Confini mappa
	if position.x < 0 or position.x > 3000 or position.y < 0 or position.y > 3000:
		queue_free()


# Gestione collisione con i nemici
func _on_body_entered(body):
	if body.is_in_group("enemies"):
		if body.has_method("take_damage"):
			body.take_damage(damage)
		queue_free()  # Il proiettile sparisce dopo il colpo

		# Se colpisce i muri (che di solito sono nel gruppo "muri" o sono StaticBody2D)
	# Se non hai assegnato gruppi ai muri, colpirà tutto ciò che ha una collisione
	elif body is StaticBody2D or body.is_in_group("walls"):
		# Qui potresti aggiungere un piccolo effetto particellare di "scintilla"
		queue_free()
