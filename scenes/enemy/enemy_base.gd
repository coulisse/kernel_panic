extends CharacterBody2D

# --- PROPRIETÀ IA (Esportate per l'Inspector) ---
@export var speed = 250.0          # Ora funge da Velocità Massima
@export var detectionRange = 500.0
@export var health = 1
@export var damage_amount = 20.0

# --- STATO INTERNO ---
var state = "PATROL"
var nextDecisionTime = 0.0
var idleDirection = Vector2.ZERO
var acceleration_power = 1200.0    # Forza dell'accelerazione
var DRAG = 600.0                   # Attrito quando non accelera

func _ready():
	add_to_group("enemies")
	
	# Layer 1: Mondo, Player e Nemici
	collision_layer = 1
	collision_mask = 1
	
	# Nota: Sprite2D e CollisionShape2D sono gestiti nella scena .tscn

func _physics_process(delta):
	var player = get_tree().get_first_node_in_group("player")
	if not player: return

	var distanceToPlayer = global_position.distance_to(player.global_position)
	var currentTime = Time.get_ticks_msec()

	# 1. DETERMINAZIONE STATO
	if distanceToPlayer < detectionRange:
		state = "CHASE"
	else:
		state = "PATROL"

	# 2. CALCOLO DIREZIONE (ACCELERAZIONE)
	var move_direction = Vector2.ZERO
	
	match state:
		"CHASE":
			move_direction = (player.global_position - global_position).normalized()
		"PATROL":
			move_direction = handlePatrol(currentTime)

	# 3. APPLICAZIONE FISICA (Replica Arcade Physics)
	if move_direction != Vector2.ZERO:
		# Accelera verso la direzione
		velocity += move_direction * acceleration_power * delta
	else:
		# Applica attrito (Drag) se non c'è input di movimento
		velocity = velocity.move_toward(Vector2.ZERO, DRAG * delta)

	# 4. LIMITE VELOCITÀ MASSIMA (Il punto cruciale)
	var current_max = speed if state == "CHASE" else speed * 0.4
	if velocity.length() > current_max:
		velocity = velocity.limit_length(current_max)

	# 5. ROTAZIONE
	if velocity.length() > 10:
		rotation = velocity.angle()

	# 6. ESECUZIONE MOVIMENTO E DANNO COLLISIONE
	if move_and_slide():
		for i in get_slide_collision_count():
			var collision = get_slide_collision(i)
			var collider = collision.get_collider()
			
			if collider.is_in_group("player") and collider.has_method("take_damage"):
				collider.take_damage(damage_amount)

# --- LOGICA COMPORTAMENTALE ---

func handlePatrol(time) -> Vector2:
	if time > nextDecisionTime:
		nextDecisionTime = time + randf_range(1500, 3000)
		
		# 60% probabilità di scegliere una nuova direzione, altrimenti resta fermo
		if randf() > 0.4:
			var randomAngle = randf() * PI * 2
			idleDirection = Vector2.from_angle(randomAngle)
		else:
			idleDirection = Vector2.ZERO
			
	return idleDirection

# --- RICEZIONE DANNI ---

func take_damage():
	health -= 1
	
	# Feedback visivo: Flash Bianco/Trasparente
	var t = create_tween()
	t.tween_property(self, "modulate", Color(5, 5, 5, 1), 0.05)
	t.tween_property(self, "modulate", Color.WHITE, 0.05)
	
	if health <= 0:
		die()

func die():
	# Notifica la GameScene per eventuali statistiche o spawn
	var main = get_tree().current_scene
	if main.has_method("enemy_died"):
		main.enemy_died()
		
	# Effetto morte semplice prima di sparire
	queue_free()
