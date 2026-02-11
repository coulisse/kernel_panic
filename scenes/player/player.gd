extends CharacterBody2D

# Cache mounts per evitare di ricreare l'array ogni frame
var _mounts: Array[Node2D] = []

# Calcola una lista di angoli (in radianti) relativi alla rotazione base, in base al tipo di direzione
func get_fire_angles(direction_enum_array: Array, base_angle: float) -> Array:
	var angles = []
	for dir in direction_enum_array:
		match dir:
			ItemDataWeapon.Direction.FRONT:
				angles.append(base_angle)
			ItemDataWeapon.Direction.RIGHT:
				angles.append(base_angle + PI/2)
			ItemDataWeapon.Direction.REAR:
				angles.append(base_angle + PI)
			ItemDataWeapon.Direction.LEFT:
				angles.append(base_angle - PI/2)
			ItemDataWeapon.Direction.FRONT_DIAGONALS:
				angles.append(base_angle + PI/4)
				angles.append(base_angle - PI/4)
			ItemDataWeapon.Direction.REAR_DIAGONALS:
				angles.append(base_angle + 3*PI/4)
				angles.append(base_angle - 3*PI/4)
			ItemDataWeapon.Direction.ALL_DIAGONALS:
				angles.append(base_angle + PI/4)
				angles.append(base_angle - PI/4)
				angles.append(base_angle + 3*PI/4)
				angles.append(base_angle - 3*PI/4)
			ItemDataWeapon.Direction.SPREAD3:
				angles.append(base_angle)
				angles.append(base_angle + 0.18)
				angles.append(base_angle - 0.18)
			ItemDataWeapon.Direction.CIRCLE:
				var n = 8
				for i in range(n):
					angles.append(base_angle + i * (2*PI/n))
			_:
				angles.append(base_angle)
	return angles

# --- CONFIGURAZIONE MOVIMENTO (Logica Phaser) ---
@export var base_speed = 300.0
@export var base_acceleration = 5.0
@export var brake_force = 14.0
@export var friction = 4.0
@export var base_turn_speed = 0.05
@export var bounce_cofficent = 0.6
@export var bounce_force = 300
@export var drift_factor: float = 0.08
@export var min_speed: float = 50.0 # Velocità minima sempre attiva

# --- STATO GIOCATORE ---
@export var base_shield = 100.0
@export var max_health = 100.0
@export var base_shield_regen_rate = 6.0
@export var shield_regen_delay = 3.0

#---- STATI LOCALI assegnati ai valori base, modificabili da core upgrades ---	
var max_speed = base_speed
var acceleration = base_acceleration
var max_shield = base_shield
var shield_regen_rate = base_shield_regen_rate
var turn_speed = base_turn_speed


# --- RISORSE ---
const BASIC_WEAPON = preload("res://scenes/items/buyable/wp_basic.tres")
var fallback_bullet_scene = preload("res://scenes/fallback_bullet/fallback_bullet.tscn")
# Riferimento flessibile al Joystick
var joystick: Control
var touch_index: int = -1

var trail_particles: GPUParticles2D
var _trail_process_material: ParticleProcessMaterial
var _trail_scale_factor: float = 0.0
var _trail_scale_speed: float = 1.333333
var _trail_scale_min_base: float = 0.2
var _trail_scale_max_base: float = 0.6
var shield = max_shield
var health = max_health
var current_speed = 0.0
var time_since_last_hit = 0.0
var can_be_hit = true
var fire_rate = 0.05
var _time_since_last_shot = [0.0, 0.0, 0.0, 0.0] # uno per ogni slot

var total_data_money: int = 0

@onready var mount_front = $mount_front
@onready var mount_right = $mount_right
@onready var mount_rear = $mount_rear
@onready var mount_left = $mount_left
@onready var shoot_sound_front = $ShootSoundFront
@onready var shoot_sound_right = $ShootSoundRight
@onready var shoot_sound_rear = $ShootSoundRear
@onready var shoot_sound_left = $ShootSoundLeft
@onready var ship_sprite = $Sprite2D
@onready var camera_2d = $Camera2D
@onready var collision_sound = $Collision

# Screen shake tuning
@export var heavy_hit_fraction: float = 0.1
@export var heavy_hit_min_health_loss: float = 5.0
@export var heavy_hit_shake_strength: float = 9.0
@export var heavy_hit_shake_duration: float = 0.22

# Invulnerability tuning
@export var hit_invulnerable_time: float = 0.3
@export var level_start_invulnerable_time: float = 2.0

# Gate absorb tuning
@export var gate_absorb_duration: float = 0.6
@export var gate_absorb_scale: float = 0.05

var _shake_time: float = 0.0
var _shake_duration: float = 0.0
var _shake_strength: float = 0.0
var _shake_base_offset: Vector2 = Vector2.ZERO
var _invuln_token: int = 0
var _flash_time: float = 0.0
var _flash_step: float = 0.08
var _flash_elapsed: float = 0.0
var _flash_visible: bool = false
var _collision_sfx_cooldown: float = 0.0
var _is_gate_absorbing: bool = false
var _gate_absorb_tween: Tween

var _shoot_sounds: Array[AudioStreamPlayer2D] = []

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
	if camera_2d:
		_shake_base_offset = camera_2d.offset
	set_process(true)
	
	# Cache mounts
	_mounts = [mount_front, mount_right, mount_rear, mount_left]
	
	# Cache shoot sounds
	_shoot_sounds = [shoot_sound_front, shoot_sound_right, shoot_sound_rear, shoot_sound_left]
	
	_equip_default_weapon()
	mount_weapons()
	_sync_ui()
	_log_initial_state()


func mount_weapons():
	var mounts = [mount_front, mount_right, mount_rear, mount_left]
	for i in range(_equipped_weapons.size()):
		var mount = mounts[i]
		# Remove existing weapon sprites
		for child in mount.get_children():
			child.queue_free()
		var weapon_data = _equipped_weapons[i]
		if weapon_data["weapon"]:
			var sprite = _create_weapon_sprite(weapon_data["weapon"], mount)
			mount.add_child(sprite)


# Getter/Setter per equipped_weapons
func get_equipped_weapons() -> Array[Dictionary]:
	return _equipped_weapons.duplicate(true)

func set_equipped_weapon(slot_index: int, weapon_data: Dictionary):
	if slot_index < 0 or slot_index >= _equipped_weapons.size():
		push_error("Invalid slot index: " + str(slot_index))
		return
	_equipped_weapons[slot_index] = weapon_data.duplicate(true)
	Log.debug("[PLAYER SET] Slot %d: weapon=%s, fire_rate_level=%d, damage_level=%d, energy_used=%d" % [
		slot_index, weapon_data.get("weapon"), weapon_data.get("fire_rate_level", 0), weapon_data.get("damage_level", 0), weapon_data.get("energy_used", 0)
	])
	mount_weapons()
	# Allow immediate shooting at level start per ogni slot
	_time_since_last_shot.fill(999.0)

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
				Log.debug("Updating SPEED core upgrade to level %d" % _core_upgrades[ItemDataCore.CoreType.SPEED])
				max_speed = calculate_upgrade(base_speed, _core_upgrades[ItemDataCore.CoreType.SPEED])
			ItemDataCore.CoreType.SHIELD:
				Log.debug("Updating SHIELD core upgrade to level %d" % _core_upgrades[ItemDataCore.CoreType.SHIELD])
				max_shield = calculate_upgrade(base_shield, _core_upgrades[ItemDataCore.CoreType.SHIELD])
			ItemDataCore.CoreType.SHIELD_REGEN:
				Log.debug("Updating SHIELD_REGEN core upgrade to level %d" % _core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN])
				shield_regen_rate = calculate_upgrade(base_shield_regen_rate, _core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN])
			ItemDataCore.CoreType.ACCELERATION:
				Log.debug("Updating ACCELERATION core upgrade to level %d" % _core_upgrades[ItemDataCore.CoreType.ACCELERATION])
				acceleration = calculate_upgrade(base_acceleration, _core_upgrades[ItemDataCore.CoreType.ACCELERATION])
			ItemDataCore.CoreType.TURN_SPEED:
				Log.debug("Updating TURN_SPEED core upgrade to level %d" % _core_upgrades[ItemDataCore.CoreType.TURN_SPEED])
				turn_speed = calculate_upgrade(base_turn_speed, _core_upgrades[ItemDataCore.CoreType.TURN_SPEED])
	else:
		push_error("Invalid core upgrade key: " + str(key))

func calculate_upgrade(base: float, level: int) -> float:
	var result = base * (1.0 + level * 0.2) # Increase of 20% per level
	Log.debug("Calculating upgrade: base=%f, level=%d, result=%f" % [base, level, result])
	return result   	

func get_core_upgrade(key: ItemDataCore.CoreType):
	if key in _core_upgrades:
		return _core_upgrades[key]
	return null


func _physics_process(delta):
	var parent = get_parent()
	if parent and parent.get("isGameOver") == true:
		return

	for i in range(_time_since_last_shot.size()):
		_time_since_last_shot[i] += delta
	time_since_last_hit += delta
	if _collision_sfx_cooldown > 0.0:
		_collision_sfx_cooldown = max(0.0, _collision_sfx_cooldown - delta)

	# Rigenerazione scudo
	if time_since_last_hit >= shield_regen_delay and shield < max_shield:
		shield = move_toward(shield, max_shield, shield_regen_rate * delta)
		_sync_ui()

	var joy_vec = Vector2.ZERO
	if joystick and joystick.has_method("get_velocity"):
		joy_vec = joystick.get_velocity()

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
	# Rampa la dimensione della scia per evitare un salto immediato
	var trail_target = 1.0 if is_accelerating else 0.0
	_trail_scale_factor = move_toward(_trail_scale_factor, trail_target, _trail_scale_speed * delta)
	if _trail_process_material:
		var scale_factor = lerp(0.4, 1.0, _trail_scale_factor)
		_trail_process_material.scale_min = _trail_scale_min_base * scale_factor
		_trail_process_material.scale_max = _trail_scale_max_base * scale_factor

	if is_accelerating:
		current_speed += acceleration
		trail_particles.emitting = true
	elif is_braking:
		current_speed -= brake_force
		trail_particles.emitting = false
	else:
		current_speed = move_toward(current_speed, min_speed, friction)
		trail_particles.emitting = false

	current_speed = clamp(current_speed, min_speed, max_speed)
	# --- MODIFICA DRIFT: La velocità non segue più istantaneamente la rotazione ---
	var target_velocity = Vector2.from_angle(rotation) * current_speed
	velocity = velocity.lerp(target_velocity, drift_factor)

	# 3. SPARO: cicla su tutti i mount/slot
	for i in range(_equipped_weapons.size()):
		var weapon_data = _equipped_weapons[i]
		var weapon_res = weapon_data["weapon"]
		var weapon_rate = fire_rate
		if weapon_res:
			if _has_property(weapon_res, "base_fire_rate"):
				weapon_rate = weapon_res.base_fire_rate
				# Apply fire_rate_level upgrade (each level reduces fire rate by 10%)
				var fire_rate_level = weapon_data["fire_rate_level"]
				if fire_rate_level > 0:
					weapon_rate *= (1.0 - fire_rate_level * 0.1)
		if weapon_res and Input.is_action_just_pressed("ui_fire"):
			fire_bullet(weapon_data, _mounts[i], i)
			_time_since_last_shot[i] = 0.0
		elif weapon_res and Input.is_action_pressed("ui_fire"):
			if _time_since_last_shot[i] >= weapon_rate:
				# Log fire rate only when actually firing
				if weapon_data["fire_rate_level"] > 0:
					Log.debug("[WEAPON] Slot %d firing with fire_rate_level=%d, rate=%.3f" % [i, weapon_data["fire_rate_level"], weapon_rate])
				fire_bullet(weapon_data, _mounts[i], i)
				_time_since_last_shot[i] = 0.0
	move_and_slide()

	if get_slide_collision_count() > 0:
		var collision = get_last_slide_collision()
		var collider = collision.get_collider()
		if collision_sound and _collision_sfx_cooldown <= 0.0:
			collision_sound.play()
			_collision_sfx_cooldown = 0.15
		velocity = velocity.bounce(collision.get_normal()) * bounce_cofficent
		velocity += collision.get_normal() * bounce_force
		current_speed = velocity.length()
		if collider and collider.is_in_group("walls"):
			var border_damage = ProjectSettings.get_setting("custom/general/border_damage", 5)
			if border_damage > 0:
				take_damage(border_damage, false)
		if get_parent().has_method("apply_elastic_impact"):
			get_parent().apply_elastic_impact(collision.get_position(), velocity.length())


func _process(delta):
	# Camera shake update
	if not camera_2d:
		return
	# White flash blinking
	if _flash_time > 0.0:
		_flash_time -= delta
		_flash_elapsed += delta
		if _flash_elapsed >= _flash_step:
			_flash_elapsed = 0.0
			_flash_visible = not _flash_visible
			var white_flash = get_node("WhiteFlash")
			white_flash.visible = _flash_visible
			white_flash.modulate = Color.WHITE if _flash_visible else Color.TRANSPARENT
		if _flash_time <= 0.0:
			var white_flash_end = get_node("WhiteFlash")
			white_flash_end.visible = false
			white_flash_end.modulate = Color.TRANSPARENT
			_flash_visible = false
	if _shake_time > 0.0:
		_shake_time -= delta
		var t = clamp(_shake_time / _shake_duration, 0.0, 1.0)
		var strength = _shake_strength * t
		camera_2d.offset = _shake_base_offset + Vector2(
			randf_range(-1.0, 1.0),
			randf_range(-1.0, 1.0)
		) * strength
	else:
		if camera_2d.offset != _shake_base_offset:
			camera_2d.offset = _shake_base_offset


func play_gate_absorb(gate_position: Vector2, duration: float = -1.0) -> void:
	if _is_gate_absorbing:
		return
	_is_gate_absorbing = true
	var use_duration = duration if duration > 0.0 else gate_absorb_duration
	can_be_hit = false
	velocity = Vector2.ZERO
	current_speed = 0.0
	if trail_particles:
		trail_particles.emitting = false
	set_physics_process(false)
	if _gate_absorb_tween and _gate_absorb_tween.is_running():
		_gate_absorb_tween.kill()
	var target_scale = scale * gate_absorb_scale
	var target_modulate = modulate
	target_modulate.a = 0.0
	_gate_absorb_tween = create_tween()
	_gate_absorb_tween.set_parallel(true)
	_gate_absorb_tween.tween_property(self, "global_position", gate_position, use_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_gate_absorb_tween.tween_property(self, "scale", target_scale, use_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_gate_absorb_tween.tween_property(self, "modulate", target_modulate, use_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await _gate_absorb_tween.finished
	visible = false


func setup_trail():
	trail_particles = GPUParticles2D.new()
	add_child(trail_particles)

	# --- TEXTURE PLASMA: Gradiente radiale per smoothness ---
	var trail_texture = GradientTexture2D.new()
	trail_texture.fill = GradientTexture2D.FILL_RADIAL
	trail_texture.fill_from = Vector2(0.5, 0.5)  # Centro
	trail_texture.fill_to = Vector2(0.0, 0.5)    # Verso bordi
	var g = Gradient.new()
	# Centro intenso azzurro-elettrico
	g.set_color(0, Color(0.6, 0.85, 1.0, 0.9))
	# Bordi sfumati azzurri
	g.set_color(1, Color(0.1, 0.4, 0.8, 0.0))
	trail_texture.gradient = g
	trail_texture.width = 64    # Risoluzione più moderata
	trail_texture.height = 64   # Quadrata

	trail_particles.texture = trail_texture

	# --- POSIZIONAMENTO ---
	trail_particles.position = Vector2(-40, 0)

	# --- MATERIAL GPU PER PRESTAZIONI OTTIMALI ---
	var process_material = ParticleProcessMaterial.new()
	_trail_process_material = process_material
	
	# Direzione e spread (GPU style) - valori ridotti per scia contenuta
	process_material.direction = Vector3(-1, 0, 0)
	process_material.initial_velocity_min = 80.0   # Velocità ridotte
	process_material.initial_velocity_max = 150.0  # Per scia più corta
	process_material.angular_velocity_min = 0.0
	process_material.angular_velocity_max = 0.0
	process_material.spread = 4.0  # Spread ridotto per effetto più concentrato
	
	# Gravity e damping
	process_material.gravity = Vector3.ZERO
	process_material.damping_min = 20.0
	process_material.damping_max = 40.0
	
	# Scale animation per effetto plasma (più spessa ma controllata)
	process_material.scale_min = _trail_scale_min_base   # Base più visibile
	process_material.scale_max = _trail_scale_max_base   # Spessore percepibile
	var scale_curve = CurveTexture.new()
	var curve = Curve.new()
	curve.add_point(Vector2(0, 0.9))    # Inizio più pieno
	curve.add_point(Vector2(0.35, 1.2)) # Espansione plasma
	curve.add_point(Vector2(1, 0.5))    # Coda più corposa
	scale_curve.curve = curve
	process_material.scale_curve = scale_curve
	
	# Colore plasma GPU ottimizzato (più intenso)
	var color_grad = Gradient.new()
	color_grad.set_color(0, Color(0.95, 0.98, 1.0, 0.9))
	color_grad.add_point(0.35, Color(0.35, 0.75, 1.0, 0.75))
	color_grad.set_color(1, Color(0.1, 0.35, 0.9, 0.0))
	var color_ramp = GradientTexture1D.new()
	color_ramp.gradient = color_grad
	process_material.color_ramp = color_ramp

	trail_particles.process_material = process_material
	
	# --- CONFIGURAZIONE GPU PARTICLES ---
	trail_particles.amount = 70       # Un po' più densa per effetto plasma
	trail_particles.lifetime = 0.245  # Accorciata del 30%
	trail_particles.preprocess = 0.05
	trail_particles.local_coords = false
	
	# Blend mode additivo per effetto luminoso plasma
	var canvas_material = CanvasItemMaterial.new()
	canvas_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	trail_particles.material = canvas_material

	trail_particles.emitting = false


func _sync_ui():
	if get_parent().has_method("update_ui"):
		get_parent().update_ui(health, shield, total_data_money)


func take_damage(amount, apply_knockback: bool = true):
	if not can_be_hit:
		return
	time_since_last_hit = 0.0
	can_be_hit = false
	var health_before = health

	if apply_knockback:
		# Applica rimbalzo dal nemico più vicino
		var enemies_in_world = get_tree().get_nodes_in_group("enemies")
		var closest_enemy = null
		var min_distance = INF
		for enemy in enemies_in_world:
			if is_instance_valid(enemy):
				var distance = global_position.distance_to(enemy.global_position)
				if distance < min_distance:
					min_distance = distance
					closest_enemy = enemy
		
		if closest_enemy:
			var knockback_direction = (global_position - closest_enemy.global_position).normalized()
			velocity = knockback_direction * bounce_force

	# Arcade-style white flash - usa nodo predefinito
	_play_white_flash(hit_invulnerable_time)

	if shield > 0:
		var damage_to_shield = min(shield, amount)
		shield -= damage_to_shield
		amount -= damage_to_shield

	if amount > 0:
		if not ProjectSettings.get_setting("custom/debug/invincible"):
			health -= amount
		var health_loss = max(0.0, health_before - health)
		var heavy_threshold = max(max_health * heavy_hit_fraction, heavy_hit_min_health_loss)
		if health_loss >= heavy_threshold:
			apply_screen_shake(heavy_hit_shake_strength, heavy_hit_shake_duration)

	_sync_ui()

	if health <= 0:
		die()
	else:
		await _start_invulnerability(hit_invulnerable_time, false)


func apply_screen_shake(strength: float, duration: float) -> void:
	if not camera_2d:
		return
	_shake_strength = max(_shake_strength, strength)
	_shake_duration = max(_shake_duration, duration)
	_shake_time = _shake_duration


func start_level_invulnerability() -> void:
	await _start_invulnerability(level_start_invulnerable_time, true)


func _start_invulnerability(duration: float, flash: bool) -> void:
	_invuln_token += 1
	var token = _invuln_token
	can_be_hit = false
	if flash:
		_play_white_flash(duration)
	if duration > 0.0:
		await get_tree().create_timer(duration).timeout
	if token == _invuln_token:
		can_be_hit = true


func _play_white_flash(duration: float) -> void:
	var white_flash = get_node("WhiteFlash")
	white_flash.visible = true
	white_flash.modulate = Color.WHITE
	_flash_time = max(0.1, duration)
	_flash_elapsed = 0.0
	_flash_visible = true


func restore_shield():
	shield = max_shield


func die():
	velocity = Vector2.ZERO
	visible = false
	trail_particles.emitting = false
	if get_parent().has_method("game_over"):
		get_parent().game_over()
	set_physics_process(false)


func _has_property(obj, prop: String) -> bool:
	# get_property_list() returns an array of dictionaries; check for a property name
	if not obj:
		return false
	for p in obj.get_property_list():
		if typeof(p) == TYPE_DICTIONARY and p.has("name") and str(p["name"]) == prop:
			return true
	return false



# Spara dal mount specificato (front, right, rear, left)
func fire_bullet(weapon_data, mount, slot_index: int):
	var weapon_res = _extract_weapon_resource(weapon_data)
	var bullet_scene_to_use = _get_bullet_scene(weapon_res)
	
	if not bullet_scene_to_use:
		return

	var weapon_sprite = _find_weapon_sprite(mount)
	var base_angle = _calculate_base_fire_angle(mount, weapon_sprite)
	var fire_dirs = _get_fire_directions(weapon_res, base_angle)
	
	# Extract damage level from weapon_data
	var damage_level = weapon_data["damage_level"]

	for angle in fire_dirs:
		var shots = _get_parallel_shot_count(weapon_res)
		var spread = 0.12 # radians between parallel shots
		
		for i in range(shots):
			var bullet = bullet_scene_to_use.instantiate()
			var offset = (i - (shots - 1) / 2.0) * spread
			var shot_angle = angle + offset

			var spawn_pos = _calculate_bullet_spawn_position(mount, weapon_sprite, weapon_res)
			bullet.global_position = spawn_pos
			bullet.global_rotation = shot_angle

			_apply_bullet_properties(bullet, weapon_res, damage_level)
			get_parent().add_child(bullet)

	# Play shoot sound for this weapon
	var sound_player = _shoot_sounds[slot_index]
	if weapon_res and weapon_res.shoot_sound:
		sound_player.stream = weapon_res.shoot_sound
	sound_player.pitch_scale = randf_range(0.9, 1.1)
	sound_player.play()


func add_data_money(amount: int):
	total_data_money += amount

	$CollectSound.pitch_scale = randf_range(0.9, 1.1)  # Varietà al suono
	$CollectSound.play()

	_sync_ui()


# ====== FUNZIONI DI SUPPORTO (HELPER FUNCTIONS) ======

func _equip_default_weapon() -> void:
	"""Equip il basic weapon nello slot 0 al start del livello."""
	_equipped_weapons[0] = {
		"weapon": BASIC_WEAPON,
		"fire_rate_level": 0,
		"damage_level": 0,
		"energy_used": 0
	}


func _log_initial_state() -> void:
	"""Registra lo stato iniziale dei weapon e core upgrades."""
	Log.debug("Player equipped weapons at level start:")
	for i in range(_equipped_weapons.size()):
		var weapon = _equipped_weapons[i]
		Log.debug("Slot %d: weapon=%s, fire_rate_level=%d, damage_level=%d, energy_used=%d" % [
			i, weapon["weapon"], weapon["fire_rate_level"], weapon["damage_level"], weapon["energy_used"]
		])
	
	Log.debug("Player core upgrades at level start:")
	for key in _core_upgrades.keys():
		Log.debug("%s: %s" % [key, _core_upgrades[key]])


func _create_weapon_sprite(weapon_resource, mount: Node2D) -> Sprite2D:
	"""Crea e configura lo sprite di un'arma."""
	Log.debug("Mounting weapon %s with sprite %s" % [weapon_resource.name, weapon_resource.sprite])
	var sprite = Sprite2D.new()
	sprite.texture = weapon_resource.sprite
	sprite.centered = true
	sprite.z_index = 1
	
	# Calculate rotation based on mount position and weapon's sprite_direction
	var mount_point = _position_to_mount(mount.position)
	sprite.rotation = weapon_resource.get_rotation_for_mount(mount_point)
	
	# Scale weapon sprite relative to ship so it doesn't appear huge
	if sprite.texture:
		var desired_ratio = 0.35 # fraction of ship height the weapon should occupy
		var weapon_size = sprite.texture.get_size()
		var ship_size = Vector2(64, 64)
		var ship_scale = Vector2.ONE
		if ship_sprite.texture:
			ship_size = ship_sprite.texture.get_size()
			ship_scale = ship_sprite.scale
		# avoid division by zero
		if weapon_size.y > 0:
			var scale_factor = (ship_size.y * ship_scale.y * desired_ratio) / weapon_size.y
			sprite.scale = Vector2.ONE * scale_factor
		else:
			sprite.scale = Vector2.ONE * 0.25
	
	return sprite


func _position_to_mount(pos: Vector2) -> ItemDataWeapon.Mount:
	"""Converte la posizione di un mount point in un Mount enum."""
	var angle = pos.angle() + PI/2  # Normalizza con 0 = su (FRONT)
	angle = wrapf(angle, 0, TAU)
	if angle < PI/4 or angle >= 7*PI/4:
		return ItemDataWeapon.Mount.FRONT
	elif angle < 3*PI/4:
		return ItemDataWeapon.Mount.RIGHT
	elif angle < 5*PI/4:
		return ItemDataWeapon.Mount.REAR
	else:
		return ItemDataWeapon.Mount.LEFT


func _extract_weapon_resource(weapon_data: Dictionary):
	"""Estrae la risorsa weapon dai dati equipaggiati."""
	return weapon_data.get("weapon")


func _get_bullet_scene(weapon_res) -> PackedScene:
	"""Ritorna la bullet scene per l'arma specificata."""
	if weapon_res and weapon_res.bullet_scene:
		return weapon_res.bullet_scene
	return fallback_bullet_scene


func _find_weapon_sprite(mount: Node2D) -> Sprite2D:
	"""Trova e ritorna il primo sprite dell'arma nel mount."""
	if mount.get_child_count() > 0:
		for child in mount.get_children():
			if child is Sprite2D:
				return child
	return null


func _calculate_base_fire_angle(mount: Node2D, weapon_sprite: Sprite2D) -> float:
	"""Calcola l'angolo base di sparo per l'arma."""
	var base_angle = mount.global_rotation - PI/2
	if weapon_sprite:
		base_angle = weapon_sprite.global_rotation - PI/2
	return base_angle


func _get_fire_directions(weapon_res, base_angle: float) -> Array:
	"""Ritorna gli angoli di sparo in base alla direzione dell'arma."""
	var fire_dirs = []
	if weapon_res and weapon_res.fire_relative_direction:
		fire_dirs = get_fire_angles(weapon_res.fire_relative_direction, base_angle)
	else:
		fire_dirs = [base_angle]
	return fire_dirs


func _get_parallel_shot_count(weapon_res) -> int:
	"""Ritorna il numero di colpi paralleli da sparare."""
	if weapon_res:
		return int(weapon_res.parallel_shot_number)
	return 1


func _calculate_bullet_spawn_position(mount: Node2D, weapon_sprite: Sprite2D, weapon_res) -> Vector2:
	"""Calcola la posizione di spawn del proiettile alla punta dell'arma."""
	var spawn_pos = mount.global_position

	if weapon_sprite and weapon_res and _has_property(weapon_res, "fire_point"):
		spawn_pos = weapon_sprite.to_global(weapon_res.fire_point)
		return spawn_pos
	
	if weapon_sprite and weapon_sprite.texture:
		var sprite_len = weapon_sprite.texture.get_height() * weapon_sprite.scale.y
		var punta_vett = Vector2(0, -sprite_len/2).rotated(weapon_sprite.global_rotation)
		spawn_pos = weapon_sprite.global_position + punta_vett
	
	return spawn_pos


func _apply_bullet_properties(bullet: Node2D, weapon_res, damage_level: int = 0) -> void:
	"""Applica le proprietà dell'arma al proiettile."""
	# Apply weapon-defined bullet speed if available
	if weapon_res and weapon_res.bullet_speed:
		bullet.speed = weapon_res.bullet_speed

	# Apply damage upgrade
	var base_damage = bullet.damage
	bullet.damage = base_damage * (1.0 + damage_level * 0.15)
	if damage_level > 0:
		Log.debug("[BULLET] damage_level=%d, base_damage=%.1f, upgraded_damage=%.1f" % [damage_level, base_damage, bullet.damage])

	# Apply weapon-defined sprite if provided, without modifying shared resources
	if weapon_res and weapon_res.bullet_sprite:
		_apply_bullet_sprite(bullet, weapon_res.bullet_sprite)


func _apply_bullet_sprite(bullet: Node2D, sprite_texture: Texture2D) -> void:
	"""Applica la sprite dell'arma al proiettile."""
	if bullet.has_node("AnimatedSprite2D"):
		var anim = bullet.get_node("AnimatedSprite2D")
		var new_frames = SpriteFrames.new()
		if not new_frames.has_animation("default"):
			new_frames.add_animation("default")
		new_frames.clear("default")
		new_frames.add_frame("default", sprite_texture)
		anim.sprite_frames = new_frames
		anim.play("default")
	elif bullet.has_node("SpriteBullet"):
		var sb = bullet.get_node("SpriteBullet")
		if sb is Sprite2D:
			sb.texture = sprite_texture
	else:
		var s2 = Sprite2D.new()
		s2.texture = sprite_texture
		s2.centered = true
		bullet.add_child(s2)
