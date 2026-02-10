extends CharacterBody2D

# --- PROPRIETÀ IA ---
@export var speed = 250.0
@export var detection_range = 500.0
@export var health = 12
@export var damage_amount = 40.0
@export var data_reward = 1

# Screen shake parameters for high-resistance enemies
@export var shake_resistance_override: float = -1.0
@export var shake_resistance_threshold: float = 10.0
@export var shake_chance: float = 0.25
@export var shake_strength: float = 4.0
@export var shake_duration: float = 0.14

# --- SISTEMA DI SPARO ---
@export var bullet_type: BulletType = BulletType.NONE
@export var fire_rate: float = 1.0
enum BulletType { NONE, NORMAL, FAST, TRIPLE, FAN, CIRCLE, CROSS, SPIRAL }

var explosion_scene = preload("res://scenes/effects/explosion.tscn")
var data_reward_scene = preload("res://scenes/items/data_money.tscn")

var bullet_scenes = {
	BulletType.NORMAL: preload("res://scenes/bullets/enemy_bullet_normal.tscn"),
	BulletType.FAST: preload("res://scenes/bullets/enemy_bullet_fast.tscn"),
	BulletType.TRIPLE: preload("res://scenes/bullets/enemy_bullet_normal.tscn"),
	BulletType.FAN: preload("res://scenes/bullets/enemy_bullet_fan.tscn"),
	BulletType.CIRCLE: preload("res://scenes/bullets/enemy_bullet_circle.tscn"),
	BulletType.CROSS: preload("res://scenes/bullets/enemy_bullet_cross.tscn"),
	BulletType.SPIRAL: preload("res://scenes/bullets/enemy_bullet_spiral.tscn")
}

var time_since_last_shot = 0.0
var spiral_offset = 0.0  # Usato per l'effetto SPIRAL

# --- STATO INTERNO ---
var state = "PATROL"
var next_decision_time = 0.0
var idle_direction = Vector2.ZERO
var acceleration_power = 1200.0
var drag = 600.0
var dodge_direction = Vector2.ZERO  # Direzione di schivata quando bloccato
var dodge_timer = 0.0  # Durata della schivata
var _max_health: float = 1.0


func _ready():
	if health == null:
		health = 1
	_max_health = float(health)
	add_to_group("enemies")
	collision_layer = 1
	collision_mask = 1

	# Aggiungi un offset casuale al timer di sparo per evitare sincronizzazione
	time_since_last_shot = randf() * 3


func _physics_process(delta):
	var player = get_tree().get_first_node_in_group("player")
	if not player:
		return

	var ditance_to_player = global_position.distance_to(player.global_position)
	var current_time = Time.get_ticks_msec()

	time_since_last_shot += delta

	# Incremento costante per l'effetto spirale
	spiral_offset += delta * 5.0

	if ditance_to_player < detection_range:
		state = "CHASE"
	else:
		state = "PATROL"

	var move_direction = Vector2.ZERO

	match state:
		"CHASE":
			var direction_to_player = (player.global_position - global_position).normalized()

			# Se in schivata, continua per un po' prima di ritornare
			if dodge_timer > 0.0:
				dodge_timer -= delta
				move_direction = dodge_direction
				# Ruota verso la direzione di schivata
				look_at(global_position + dodge_direction)
			else:
				move_direction = direction_to_player
				# Ruota verso il giocatore
				look_at(player.global_position)

			if bullet_type != BulletType.NONE and time_since_last_shot >= fire_rate:
				fire_bullet()
				time_since_last_shot = 0.0
		"PATROL":
			move_direction = handle_patrol(current_time)

	if move_direction != Vector2.ZERO:
		velocity += move_direction * acceleration_power * delta
	else:
		velocity = velocity.move_toward(Vector2.ZERO, drag * delta)

	var current_max = speed if state == "CHASE" else speed * 0.4
	if velocity.length() > current_max:
		velocity = velocity.limit_length(current_max)

	if state == "PATROL" and velocity.length() > 10:
		rotation = velocity.angle()
	if ProjectSettings.get_setting("custom/debug/enemy_freezed"):
		pass
	else:
		move_and_slide()

	# Rileva collisioni e applica steering perpendicolare
	for i in get_slide_collision_count():
		var collision = get_slide_collision(i)
		var collider = collision.get_collider()

		if collider.is_in_group("player"):
			if collider.has_method("take_damage"):
				collider.take_damage(damage_amount)
		elif collider.is_in_group("enemies"):
			# Non fare nulla quando tocca altri nemici (no rimbalzo)
			pass
		else:
			# È un ostacolo, attiva la schivata solo se collisione frontale
			if state == "CHASE" and dodge_timer <= 0.0 and velocity.length() > 0:
				var normal = collision.get_normal()
				var velocity_direction = velocity.normalized()
				# Controlla se la collisione è frontale (dot product negativo = andare contro)
				var dot_product = velocity_direction.dot(-normal)

				if dot_product > 0.1:  # Solo collisioni abbastanza frontali
					# Calcola una direzione perpendicolare alla normale con angolo casuale (70-110 gradi)
					var random_angle = randf_range(deg_to_rad(70), deg_to_rad(110))
					if randf() > 0.5:
						random_angle = -random_angle
					var perp = normal.rotated(random_angle)
					dodge_direction = perp.normalized()
					# Durata della schivata variabile (0.3 - 0.6 secondi)
					dodge_timer = randf_range(0.3, 0.6)


# --- FUNZIONI DI SPARO AGGIORNATE ---


func fire_bullet():
	if not bullet_scenes.has(bullet_type):
		return
	var b_scene = bullet_scenes[bullet_type]
	if not b_scene:
		return

	match bullet_type:
		BulletType.TRIPLE:
			var angles = [-0.26, 0.0, 0.26]
			for offset in angles:
				_spawn_bullet(b_scene, rotation + offset)

		BulletType.FAN:
			var angles = [-0.52, -0.17, 0.17, 0.52]
			for offset in angles:
				_spawn_bullet(b_scene, rotation + offset)

		BulletType.CIRCLE:
			var bullet_count = 12
			for i in range(bullet_count):
				var angle = i * (TAU / bullet_count)
				_spawn_bullet(b_scene, angle)

		BulletType.CROSS:
			# Spara in 4 direzioni ortogonali (fisse rispetto al mondo o al nemico)
			for i in range(4):
				var angle = i * (PI / 2)  # 0, 90, 180, 270 gradi
				_spawn_bullet(b_scene, angle)

		BulletType.SPIRAL:
			# Esegue una raffica di 10 proiettili uno dopo l'altro
			for i in range(10):
				# Controlla se il nemico è ancora valido
				if not is_instance_valid(self) or not is_node_ready():
					return

				# L'angolo cambia leggermente per ogni proiettile della raffica
				var angle = spiral_offset + (i * 0.2)
				_spawn_bullet(b_scene, angle)

				# Aspettiamo un tempo brevissimo tra un proiettile e l'altro
				if not is_node_ready():
					return
				var tree = get_tree()
				if not tree:
					return
				await tree.create_timer(0.05).timeout

		_:
			_spawn_bullet(b_scene, rotation)


func _spawn_bullet(b_scene: PackedScene, angle: float):
	var b = b_scene.instantiate() as Node2D
	if not b:
		return

	var spawn_dist = 45.0
	b.global_position = global_position + Vector2.from_angle(angle) * spawn_dist
	b.global_rotation = angle

	if "speed" in b:
		var enemy_forward_speed = velocity.dot(Vector2.from_angle(angle))
		b.speed += max(0, enemy_forward_speed)

	get_parent().add_child(b)


func handle_patrol(time) -> Vector2:
	if time > next_decision_time:
		next_decision_time = time + randf_range(1500, 3000)
		idle_direction = Vector2.from_angle(randf() * PI * 2) if randf() > 0.4 else Vector2.ZERO
	return idle_direction


func take_damage(amount: float = 1.0):
	if health == null:
		health = 1
	health -= amount
	# Screen shake only for very resistant enemies, and only sometimes
	var resistance = shake_resistance_override if shake_resistance_override >= 0.0 else _max_health
	if resistance >= shake_resistance_threshold and randf() <= shake_chance:
		var player = get_tree().get_first_node_in_group("player")
		if player and player.has_method("apply_screen_shake"):
			player.apply_screen_shake(shake_strength, shake_duration)
	if health <= 0:
		die()


func die():
	var main = get_tree()
	if not main:
		queue_free()
		return
	var current_scene = main.current_scene
	spawn_explosion()
	spawn_data_reward()
	if is_instance_valid(current_scene) and current_scene.has_method("enemy_died"):
		current_scene.enemy_died()
	queue_free()


func spawn_explosion():
	var expl = explosion_scene.instantiate()
	expl.global_position = global_position
	if expl is AnimatedSprite2D:
		var animations = expl.sprite_frames.get_animation_names()
		var anim_name = animations[randi() % animations.size()] if animations.size() > 0 else "default"
		expl.sprite_frames.set_animation_loop(anim_name, false)
		expl.play(anim_name)
		expl.animation_finished.connect(expl.queue_free)
# Aggiungilo alla scena principale, non come figlio del nemico
# altrimenti se il nemico muore, l'esplosione sparisce subito
	get_tree().current_scene.add_child(expl)


func spawn_data_reward():
	if data_reward <= 0:
		return

	if data_reward_scene:
		var data_item = data_reward_scene.instantiate()
		data_item.global_position = global_position
		# Inietta il valore del premio definito nell'export
		if "value" in data_item:
			data_item.value = data_reward  #assegna il valore del premio in moneta dati
		#get_tree().current_scene.call_deferred(data_item)
		get_tree().current_scene.add_child.call_deferred(data_item)


# ============ GATE SYSTEM - ENRAGE ============

func apply_enrage(speed_mult: float, damage_mult: float, range_mult: float) -> void:
	"""Applica buff di enrage ai nemici quando il gate timeout scade."""
	speed *= speed_mult
	damage_amount *= damage_mult
	detection_range *= range_mult
	Log.debug("Enemy enraged: speed=%.1fx, damage=%.1fx, range=%.1fx" % [speed_mult, damage_mult, range_mult])
