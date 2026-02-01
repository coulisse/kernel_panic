extends CharacterBody2D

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
@export var bounce_force = 70
@export var drift_factor: float = 0.08
@export var min_speed: float = 50.0 # Velocità minima sempre attiva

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
var _time_since_last_shot = [0.0, 0.0, 0.0, 0.0] # uno per ogni slot

var total_data_money: int = 0

@onready var mount_front = $mount_front
@onready var mount_right = $mount_right
@onready var mount_rear = $mount_rear
@onready var mount_left = $mount_left
@onready var shoot_sound = $ShootSound
@onready var ship_sprite = $Sprite2D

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
	# Assicura che tutte le variabili base abbiano un valore float valido
	if base_speed == null:
		base_speed = 300.0
	if base_acceleration == null:
		base_acceleration = 5.0
	if brake_force == null:
		brake_force = 14.0
	if friction == null:
		friction = 4.0
	if base_turn_speed == null:
		base_turn_speed = 0.05
	if bounce_cofficent == null:
		bounce_cofficent = 0.6
	if bounce_force == null:
		bounce_force = 70.0
	if drift_factor == null:
		drift_factor = 0.08
	if min_speed == null:
		min_speed = 50.0
	if base_shield == null:
		base_shield = 100.0
	if max_health == null:
		max_health = 100.0
	if base_shield_regen_rate == null:
		base_shield_regen_rate = 12.0
	if shield_regen_delay == null:
		shield_regen_delay = 3.0
	add_to_group("player")
	setup_trail()
	joystick = get_tree().get_first_node_in_group("joystick_group")
	
	# Equip default weapon in slot 0
	var basic_weapon = load("res://scenes/items/buyable/wp_basic.tres")
	if basic_weapon:
		_equipped_weapons[0] = {
			"weapon": basic_weapon,
			"fire_rate_level": 0,
			"damage_level": 0,
			"energy_used": 0
		}
	
	mount_weapons()
	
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


func mount_weapons():
	var mounts = [mount_front, mount_right, mount_rear, mount_left]
	for i in range(_equipped_weapons.size()):
		var mount = mounts[i]
		# Remove existing weapon sprites
		for child in mount.get_children():
			child.queue_free()
		var weapon_data = _equipped_weapons[i]
		if weapon_data["weapon"]:
			Log.debug("Mounting weapon %s with sprite %s at mount %d" % [weapon_data["weapon"].name, weapon_data["weapon"].sprite, i])
			var sprite = Sprite2D.new()
			sprite.texture = weapon_data["weapon"].sprite
			# Center sprite and render above ship
			sprite.centered = true
			sprite.z_index = 1
			# The weapon sprite assets are authored facing "up" (-Y).
			# To align the sprite 'front' with the mount direction use mount.angle + PI/2
			var mount_angle = mount.position.angle()
			sprite.rotation = mount_angle + PI/2
			# Scale weapon sprite relative to ship so it doesn't appear huge
			if sprite.texture:
				var desired_ratio = 0.35 # fraction of ship height the weapon should occupy — tweak this
				var weapon_size = sprite.texture.get_size()
				var ship_size = Vector2(64, 64)
				var ship_scale = Vector2.ONE
				if ship_sprite and ship_sprite.texture:
					ship_size = ship_sprite.texture.get_size()
					ship_scale = ship_sprite.scale
				# avoid division by zero
				if weapon_size.y > 0:
					var scale_factor = (ship_size.y * ship_scale.y * desired_ratio) / weapon_size.y
					sprite.scale = Vector2.ONE * scale_factor
				else:
					sprite.scale = Vector2.ONE * 0.25
			mount.add_child(sprite)


# Getter/Setter per equipped_weapons
func get_equipped_weapons() -> Array[Dictionary]:
	return _equipped_weapons.duplicate(true)

func set_equipped_weapon(slot_index: int, weapon_data: Dictionary):
	if slot_index < 0 or slot_index >= _equipped_weapons.size():
		push_error("Invalid slot index: " + str(slot_index))
		return
	_equipped_weapons[slot_index] = weapon_data.duplicate(true)
	mount_weapons()
	# Allow immediate shooting at level start per ogni slot
	for i in range(_time_since_last_shot.size()):
		_time_since_last_shot[i] = 999.0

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
				if base_speed != null:
					max_speed = calculate_upgrade(base_speed, _core_upgrades[ItemDataCore.CoreType.SPEED])
			ItemDataCore.CoreType.SHIELD:
				Log.debug("Updating SHIELD core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.SHIELD]))
				if base_shield != null:
					max_shield = calculate_upgrade(base_shield, _core_upgrades[ItemDataCore.CoreType.SHIELD])
			ItemDataCore.CoreType.SHIELD_REGEN:
				Log.debug("Updating SHIELD_REGEN core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN]))
				if base_shield_regen_rate != null:
					shield_regen_rate = calculate_upgrade(base_shield_regen_rate, _core_upgrades[ItemDataCore.CoreType.SHIELD_REGEN])
			ItemDataCore.CoreType.ACCELERATION:
				Log.debug("Updating ACCELERATION core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.ACCELERATION]))
				if base_acceleration != null:
					acceleration = calculate_upgrade(base_acceleration, _core_upgrades[ItemDataCore.CoreType.ACCELERATION])
			ItemDataCore.CoreType.TURN_SPEED:
				Log.debug("Updating TURN_SPEED core upgrade to level " + str(_core_upgrades[ItemDataCore.CoreType.TURN_SPEED]))
				if base_turn_speed != null:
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

	for i in range(_time_since_last_shot.size()):
		_time_since_last_shot[i] += delta
	time_since_last_hit += delta

	# Rigenerazione scudo
	if shield_regen_delay != null and time_since_last_hit >= shield_regen_delay and shield < max_shield:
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

	if is_accelerating:
		current_speed += acceleration
		trail_particles.emitting = true
	elif is_braking:
		if brake_force != null:
			current_speed -= brake_force
		trail_particles.emitting = false
	else:
		#current_speed = move_toward(current_speed, 0, friction)
		if friction != null:
			current_speed = move_toward(current_speed, min_speed, friction)
		trail_particles.emitting = false

	#current_speed = clamp(current_speed, 0, max_speed)
	current_speed = clamp(current_speed, min_speed, max_speed)
	#velocity = Vector2.from_angle(rotation) * current_speed
	# --- MODIFICA DRIFT: La velocità non segue più istantaneamente la rotazione ---
	var target_velocity = Vector2.from_angle(rotation) * current_speed
	velocity = velocity.lerp(target_velocity, drift_factor)

	# 3. SPARO: cicla su tutti i mount/slot
	var mounts = [mount_front, mount_right, mount_rear, mount_left]
	for i in range(_equipped_weapons.size()):
		var weapon_data = _equipped_weapons[i]
		var weapon_res = null
		var weapon_rate = fire_rate
		if weapon_data and weapon_data.has("weapon") and weapon_data["weapon"]:
			weapon_res = weapon_data["weapon"]
			if weapon_res and _has_property(weapon_res, "base_fire_rate") and weapon_res.base_fire_rate != null:
				weapon_rate = weapon_res.base_fire_rate
		if Input.is_action_pressed("ui_fire") and weapon_res:
			if _time_since_last_shot[i] >= weapon_rate:
				fire_bullet(weapon_data, mounts[i])
				_time_since_last_shot[i] = 0.0

	# 4. MOVIMENTO E COLLISIONE
	move_and_slide()

	if get_slide_collision_count() > 0:
		var collision = get_last_slide_collision()
		if bounce_cofficent != null:
			velocity = velocity.bounce(collision.get_normal()) * bounce_cofficent
		else:
			velocity = velocity.bounce(collision.get_normal()) * 0.6
		if bounce_force != null:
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
	trail_texture.width = 24   # Più larga
	trail_texture.height = 12  # Leggermente più bassa

	trail_particles.texture = trail_texture

	# --- POSIZIONAMENTO ---
	trail_particles.position = Vector2(-30, 0)

	# --- CONFIGURAZIONE LOGICA (EFFETTO JET) ---
	trail_particles.local_coords = false # Fondamentale: le particelle restano nel mondo
	trail_particles.gravity = Vector2.ZERO

	# Direzione e cono di emissione
	trail_particles.direction = Vector2(-1, 0) # Spara all'indietro
	trail_particles.spread = 10.0              # Getto stretto, non a ventaglio

	# Velocità di espulsione
	trail_particles.initial_velocity_min = 100.0 
	trail_particles.initial_velocity_max = 200.0

	# Attrito: fa sì che la scia "curvi" seguendo la traiettoria
	trail_particles.damping_min = 50.0
	trail_particles.damping_max = 80.0

	# --- INTENSITÀ E COLORE ---
	trail_particles.amount = 80       # Aumentate per un flusso più continuo
	trail_particles.lifetime = 0.5    # Leggermente più lunghe per vedere la curva
	trail_particles.preprocess = 0.1  # Evita il "salto" all'attivazione

	trail_particles.scale_amount_min = 0.2
	trail_particles.scale_amount_max = 1.2

	# Curva di scalata: le particelle si rimpiccioliscono col tempo
	var scale_curve = Curve.new()
	scale_curve.add_point(Vector2(0, 0.3))
	scale_curve.add_point(Vector2(1, 1.5))
	trail_particles.scale_amount_curve = scale_curve

	# --- INTENSITÀ E COLORE (MODIFICATI PER BIANCO-AZZURRO) ---
	var grad = Gradient.new()
	# Colore iniziale: Bianco purissimo con leggera punta di azzurro (molto luminoso)
	grad.set_color(0, Color(0.8, 0.9, 1.0, 0.4)) 
	# Colore finale: Azzurro ciano che sfuma nel trasparente
	grad.set_color(1, Color(0.2, 0.5, 1.0, 0.0)) 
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


func _has_property(obj, prop: String) -> bool:
	# get_property_list() returns an array of dictionaries; check for a property name
	if not obj:
		return false
	for p in obj.get_property_list():
		if typeof(p) == TYPE_DICTIONARY and p.has("name") and str(p["name"]) == prop:
			return true
	return false



# Spara dal mount specificato (front, right, rear, left)
func fire_bullet(weapon_data, mount):
	var weapon_res = null
	if weapon_data and weapon_data.has("weapon") and weapon_data["weapon"]:
		weapon_res = weapon_data["weapon"]

	# Choose bullet scene: weapon-defined override or generic front_bullet_scene
	var bullet_scene_to_use: PackedScene = null
	if weapon_res and weapon_res.bullet_scene:
		bullet_scene_to_use = weapon_res.bullet_scene
	else:
		bullet_scene_to_use = front_bullet_scene

	if not bullet_scene_to_use:
		return


	# Trova lo sprite dell'arma per la direzione base
	var weapon_sprite = null
	if mount.get_child_count() > 0:
		for child in mount.get_children():
			if child is Sprite2D:
				weapon_sprite = child
				break

	# Calcola gli angoli di sparo in base a fire_relative_direction
	# Nota: le sprite delle armi sono authorate verso -Y (up),
	# quindi l'angolo di "front" è sprite.global_rotation - PI/2
	var base_angle = mount.global_rotation - PI/2
	if weapon_sprite:
		base_angle = weapon_sprite.global_rotation - PI/2
	var fire_dirs = []
	if weapon_res and weapon_res.fire_relative_direction:
		fire_dirs = get_fire_angles(weapon_res.fire_relative_direction, base_angle)
	else:
		fire_dirs = [base_angle]

	for angle in fire_dirs:
		# Per ogni direzione, puoi anche gestire parallel_shot_number (es: spread multipli per ogni direzione)
		var shots = 1
		if weapon_res:
			shots = int(weapon_res.parallel_shot_number)
		var spread = 0.12 # radians tra colpi paralleli
		for i in range(shots):
			var b = bullet_scene_to_use.instantiate()
			var offset = (i - (shots - 1) / 2.0) * spread
			var shot_angle = angle + offset

			# Calcola la posizione della punta dell'arma
			var spawn_pos = mount.global_position
			if mount.get_child_count() > 0:
				weapon_sprite = null
				for child in mount.get_children():
					if child is Sprite2D:
						weapon_sprite = child
						break
				if weapon_sprite and weapon_sprite.texture:
					var sprite_len = weapon_sprite.texture.get_height() * weapon_sprite.scale.y
					var extra_offset = 0.0
					if weapon_res and weapon_res.bullet_tip_offset:
						extra_offset = weapon_res.bullet_tip_offset
					var punta_vett = Vector2(0, -sprite_len/2).rotated(weapon_sprite.global_rotation)
					var extra_vett = Vector2(0, -extra_offset).rotated(weapon_sprite.global_rotation)
					spawn_pos = weapon_sprite.global_position + punta_vett + extra_vett
					Log.debug("[FIRE] mount= " + str(mount.global_position) + ", weapon_sprite= " + str(weapon_sprite.global_position) + ", sprite_len= " + str(sprite_len) + ", punta_vett= " + str(punta_vett) + ", extra_vett= " + str(extra_vett) + ", spawn_pos= " + str(spawn_pos))

			b.global_position = spawn_pos
			b.global_rotation = shot_angle

			# Apply weapon-defined bullet speed if available
			if weapon_res and weapon_res.bullet_speed and _has_property(b, "speed"):
				b.speed = weapon_res.bullet_speed

			# Apply weapon-defined sprite if provided, senza modificare risorse condivise
			if weapon_res and weapon_res.bullet_sprite:
				if b.has_node("AnimatedSprite2D"):
					var anim = b.get_node("AnimatedSprite2D")
					var new_frames = SpriteFrames.new()
					if not new_frames.has_animation("default"):
						new_frames.add_animation("default")
					new_frames.clear("default")
					new_frames.add_frame("default", weapon_res.bullet_sprite)
					anim.sprite_frames = new_frames
					anim.play("default")
				elif b.has_node("SpriteBullet"):
					var sb = b.get_node("SpriteBullet")
					if sb is Sprite2D:
						sb.texture = weapon_res.bullet_sprite
				else:
					var s2 = Sprite2D.new()
					s2.texture = weapon_res.bullet_sprite
					s2.centered = true
					b.add_child(s2)

			get_parent().add_child(b)

	# play shoot sound once
	shoot_sound.pitch_scale = randf_range(0.9, 1.1)
	shoot_sound.play()


func add_data_money(amount: int):
	total_data_money += amount

	if has_node("CollectSound"):
		$CollectSound.pitch_scale = randf_range(0.9, 1.1)  # Varietà al suono
		$CollectSound.play()

	_sync_ui()
