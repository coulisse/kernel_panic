extends CharacterBody2D

# --- CONFIGURAZIONE MOVIMENTO (Logica Phaser) ---
@export var base_speed = 300.0
@export var base_acceleration = 5.0
@export var brake_force = 15.0
@export var friction = 5.0
@export var base_turn_speed = 0.07
@export var bounce_cofficent = 0.6
@export var bounce_force = 70

# --- STATO GIOCATORE ---
@export var base_shield = 100.0
@export var max_health = 100.0
@export var base_shield_regen_rate = 12.0
@export var shield_regen_delay = 3.0

#---- STATI LOCALI assegnati ai valori base, modificabili da core upgrades ---	
var max_speed = base_speed
var acceleration = base_acceleration
var max_shield = base_shield
var shield_regen_rate = base_shield_regen_rate
var turn_speed = base_turn_speed


# --- RISORSE ---
var front_bullet_scene = preload("res://scenes/front_bullet/front_bullet.tscn")
# Riferimento flessibile al Joystick
var joystick: Control
var touch_index: int = -1

var trail_particles: CPUParticles2D
var shield = max_shield
var health = max_health
var current_speed = 0.0
var time_since_last_hit = 0.0
var can_be_hit = true
var fire_rate = 0.05
var time_since_last_shot = 0.0

var total_data_money: int = 0

@onready var muzzle = $Muzzle
@onready var shoot_sound = $ShootSound

var _equipped_weapons: Array[Dictionary] = [
	{"weapon": null, "fire_rate_level": 0, "damage_level": 0, "energy_used": 0},  # Slot 0 (front)
	{"weapon": null, "fire_rate_level": 0, "damage_level": 0, "energy_used": 0},  # Slot 1 (right)
	{"weapon": null, "fire_rate_level": 0, "damage_level": 0, "energy_used": 0},  # Slot 2 (rear)
	{"weapon": null, "fire_rate_level": 0, "damage_level": 0, "energy_used": 0}   # Slot 3 (left)
]

var _core_upgrades: Dictionary = {
	ItemDataCore.CoreType.SHIELD: 0,
	ItemDataCore.CoreType.SPEED: 0,
	ItemDataCore.CoreType.MAP: false,
	ItemDataCore.CoreType.SHIELD_REGEN: 0,
	ItemDataCore.CoreType.ACCELERATION: 0,
	ItemDataCore.CoreType.TURN_SPEED: 0
}

func _ready():
	add_to_group("player")
	setup_trail()
	joystick = get_tree().get_first_node_in_group("joystick_group")
	_sync_ui()
	
	# Log equipped weapons and core upgrades at level start
	Log.debug("Player equipped weapons at level start:")
	for i in range(_equipped_weapons.size()):
		var weapon = _equipped_weapons[i]
		Log.debug("Slot %d: weapon=%s, fire_rate_level=%d, damage_level=%d, energy_used=%d" % [
			i, weapon["weapon"], weapon["fire_rate_level"], weapon["damage_level"], weapon["energy_used"]
		])
	
	Log.debug("Player core upgrades at level start:")
	for key in _core_upgrades.keys():
		Log.debug("%s: %s" % [key, _core_upgrades[key]])


# Getter/Setter per equipped_weapons
func get_equipped_weapons() -> Array[Dictionary]:
	return _equipped_weapons.duplicate(true)

func set_equipped_weapon(slot_index: int, weapon_data: Dictionary):
	if slot_index < 0 or slot_index >= _equipped_weapons.size():
		push_error("Invalid slot index: " + str(slot_index))
		return
	_equipped_weapons[slot_index] = weapon_data.duplicate(true)

func get_equipped_weapon(slot_index: int) -> Dictionary:
	if slot_index < 0 or slot_index >= _equipped_weapons.size():
		return {}
	return _equipped_weapons[slot_index].duplicate(true)


# Getter/Setter per core_upgrades
func get_core_upgrades() -> Dictionary:
	return _core_upgrades.duplicate(true)

func set_core_upgrade(key: ItemDataCore.CoreType, value):
	if key in _core_upgrades:
		_core_upgrades[key] = value
		#case per aggiornare le statistiche del giocatore in base al core upgrade
		match key:
			ItemDataCore.CoreType.SPEED:	
				Log.debug("Updating SPEED core upgrade to level" + str(_core_upgrades[ItemDataCore.CoreType.SPEED]))
				max_speed = calculate_upgrade(base_speed, _core_upgrades[ItemDataCore.CoreType.SPEED])
			ItemDataCore.CoreType.SHIELD:
				Log.debug("Updating SHIELD core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.SHIELD]))
				max_shield = calculate_upgrade(base_shield, _core_upgrades[ItemDataCore.CoreType.SHIELD])
			ItemDataCore.CoreType.SHIELD_REGEN:
				Log.debug("Updating SHIELD_REGEN core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN]))
				shield_regen_rate = calculate_upgrade(base_shield_regen_rate, _core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN])
			ItemDataCore.CoreType.ACCELERATION:
				Log.debug("Updating ACCELERATION core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.ACCELERATION]))
				acceleration = calculate_upgrade(base_acceleration, _core_upgrades[ItemDataCore.CoreType.ACCELERATION])
			ItemDataCore.CoreType.TURN_SPEED:
				Log.debug("Updating TURN_SPEED core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.TURN_SPEED]))
				turn_speed = calculate_upgrade(base_turn_speed, _core_upgrades[ItemDataCore.CoreType.TURN_SPEED])
	else:
		push_error("Invalid core upgrade key: " + str(key))

func calculate_upgrade(base: float, level: int) -> float:
	var result = base * (1.0 + level * 0.2) #Increase of 20% per level
	Log.debug("Calculating upgrade: base=", base, " level=", level, " result=", result)
	return result   	

func get_core_upgrade(key: ItemDataCore.CoreType):
	if key in _core_upgrades:
		return _core_upgrades[key]
	return null


func _physics_process(delta):
	var parent = get_parent()
	if parent and parent.get("isGameOver") == true:
		return

	time_since_last_shot += delta
	time_since_last_hit += delta

	# Rigenerazione scudo
	if time_since_last_hit >= shield_regen_delay and shield < max_shield:
		shield = move_toward(shield, max_shield, shield_regen_rate * delta)
		_sync_ui()

	var joy_vec = joystick.get_velocity()

	# 1. ROTAZIONE
	if joy_vec.length() > 0.1:
		# Ruota gsradualmente verso la direzione del joystick
		var target_angle = joy_vec.angle()
		rotation = lerp_angle(rotation, target_angle, turn_speed)
	else:
		# Supporto tastiera classico
		var rot_dir = 0
		if Input.is_action_pressed("ui_left"):
			rot_dir -= 1
		elif Input.is_action_pressed("ui_right"):
			rot_dir += 1
		rotation += rot_dir * turn_speed

	# 2. ACCELERAZIONE E GESTIONE SCIA
	# Se spingiamo il joystick in avanti (rispetto alla direzione attuale) o premiamo UP
	var is_accelerating = Input.is_action_pressed("ui_up") or (joy_vec.length() > 0.3)
	var is_braking = Input.is_action_pressed("ui_down")

	if is_accelerating:
		current_speed += acceleration
		trail_particles.emitting = true
	elif is_braking:
		current_speed -= brake_force
		trail_particles.emitting = false
	else:
		current_speed = move_toward(current_speed, 0, friction)
		trail_particles.emitting = false

	current_speed = clamp(current_speed, 0, max_speed)
	velocity = Vector2.from_angle(rotation) * current_speed

	# 3. SPARO
	if Input.is_action_pressed("ui_fire"):
		if time_since_last_shot >= fire_rate:
			fire_bullet()
			time_since_last_shot = 0.0

	# 4. MOVIMENTO E COLLISIONE
	move_and_slide()

	if get_slide_collision_count() > 0:
		var collision = get_last_slide_collision()
		velocity = velocity.bounce(collision.get_normal()) * bounce_cofficent
		velocity += collision.get_normal() * bounce_force
		current_speed = velocity.length()
		if get_parent().has_method("apply_elastic_impact"):
			get_parent().apply_elastic_impact(collision.get_position(), velocity.length())


func setup_trail():
	trail_particles = CPUParticles2D.new()
	add_child(trail_particles)

	var trail_texture = GradientTexture2D.new()
	trail_texture.fill = GradientTexture2D.FILL_RADIAL
	trail_texture.fill_from = Vector2(0.5, 0.5)
	var g = Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	trail_texture.gradient = g
	trail_texture.width = 16  # Texture più piccola per meno intensità
	trail_texture.height = 16
	trail_particles.texture = trail_texture

	# --- POSIZIONAMENTO ---
	# Sposta la scia dietro il centro dell'astronave (es. 20 pixel indietro)
	trail_particles.position = Vector2(-20, 0)

	# --- CONFIGURAZIONE LOGICA ---
	trail_particles.local_coords = false
	trail_particles.gravity = Vector2.ZERO
	trail_particles.initial_velocity_min = 0
	trail_particles.initial_velocity_max = 0

	# --- INTENSITÀ E COLORE ---
	trail_particles.amount = 40  # Meno particelle per scia meno solida
	trail_particles.lifetime = 0.3  # Durano meno
	trail_particles.scale_amount_min = 0.1
	trail_particles.scale_amount_max = 0.6

	var grad = Gradient.new()
	grad.set_color(0, Color(1, 1, 0.8, 0.6))  # Giallino bianco tenue
	grad.set_color(1, Color(1, 0.9, 0.5, 0))  # Sfuma verso giallo trasparente
	trail_particles.color_ramp = grad

	trail_particles.emitting = false


func _sync_ui():
	if get_parent().has_method("update_ui"):
		get_parent().update_ui(health, shield, total_data_money)


func take_damage(amount):
	if not can_be_hit:
		return
	time_since_last_hit = 0.0
	can_be_hit = false

	var flash_color = Color(10, 10, 10, 1)
	modulate = flash_color
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)

	if shield > 0:
		var damage_to_shield = min(shield, amount)
		shield -= damage_to_shield
		amount -= damage_to_shield

	if amount > 0:
		if ProjectSettings.get_setting("custom/debug/invincible"):
			pass
		else:
			health -= amount

	_sync_ui()

	if health <= 0:
		die()
	else:
		await get_tree().create_timer(0.2).timeout
		can_be_hit = true


func restore_shield():
	shield = max_shield


func die():
	velocity = Vector2.ZERO
	visible = false
	trail_particles.emitting = false
	if get_parent().has_method("game_over"):
		get_parent().game_over()
	set_physics_process(false)


func fire_bullet():
	if not front_bullet_scene:
		return
	var b = front_bullet_scene.instantiate()
	b.global_position = muzzle.global_position
	b.global_rotation = muzzle.global_rotation
	get_parent().add_child(b)
	shoot_sound.pitch_scale = randf_range(0.9, 1.1)
	shoot_sound.play()


func add_data_money(amount: int):
	total_data_money += amount

	if has_node("CollectSound"):
		$CollectSound.pitch_scale = randf_range(0.9, 1.1)  # Varietà al suono
		$CollectSound.play()

	_sync_ui()
