extends Area2D

@export var attraction_speed: float = 300.0
@export var lifetime: float = 2

# Questa variabile riceve il valore dal nemico (es. data_reward = 5)
var value: int = 1
var target_player: CharacterBody2D = null
var is_being_attracted: bool = false

@onready var detection_area = $DetectionArea
@onready var particles = $GPUParticles2D


func _ready():
	#add_to_group("money")   #da interfaccia
	# Collega il segnale per capire quando il player tocca la moneta
	detection_area.body_entered.connect(_on_detection_area_body_entered)
	body_entered.connect(_on_body_entered)
	#autodistruzione moneta
	get_tree().create_timer(lifetime).timeout.connect(_on_lifetime_timeout)


func _process(delta):
	if is_being_attracted and target_player:
		# Calcolo direzione verso il centro del player
		var direction = (target_player.global_position - global_position).normalized()

		# Movimento verso il player
		global_position += direction * attraction_speed * delta

		# Accelerazione progressiva per effetto "risucchio"
		attraction_speed += 25.0

		# Le particelle diventano più veloci durante il risucchio
		particles.speed_scale = 2.0


func _on_detection_area_body_entered(body: Node2D):
	if body.is_in_group("player"):
		target_player = body
		is_being_attracted = true


func _on_body_entered(body: Node2D):
	# Verifica che sia il player tramite il gruppo
	Log.debug("earned ", value, " Data!")
	if body.is_in_group("player"):
		if body.has_method("add_data_money"):
			body.add_data_money(value)
		set_deferred("monitoring", false)
		queue_free()


# Funzione per l'effetto di distruzione/affondamento
func _on_lifetime_timeout():
	if not is_being_attracted:
		# Disabilitiamo le collisioni così non può più essere presa mentre sparisce
		monitoring = false
		monitorable = false

		var tween = create_tween()
		# Impostiamo il parallelo per far accadere le cose insieme
		tween.set_parallel(true)

		# 1. Effetto rimpicciolimento (Scale)
		(
			tween
			. tween_property(self, "scale", Vector2(0.1, 0.1), 1.0)
			. set_trans(Tween.TRANS_BACK)
			. set_ease(Tween.EASE_IN)
		)

		# 2. Effetto dissolvenza (Alpha)
		tween.tween_property(self, "modulate:a", 0.0, 1.0)

		# 3. Rotazione veloce (opzionale, per dare l'idea che "affonda")
		#tween.tween_property(label, "rotation", label.rotation + 10.0, 1.0)

		# Quando il tween finisce, eliminiamo il nodo
		tween.set_parallel(false)
		tween.finished.connect(queue_free)
