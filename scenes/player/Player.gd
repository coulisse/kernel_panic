extends CharacterBody2D

# Carichiamo la scena del proiettile 
var front_bullet_scene = preload("res://scenes/front_bullet/front_bullet.tscn")

@onready var muzzle = $Muzzle 
@onready var shoot_sound = $ShootSound

var trail_particles: CPUParticles2D

# --- CONFIGURAZIONE MOVIMENTO ---
@export var MAX_SPEED = 300.0
@export var ACCELERATION = 10.0 
@export var BRAKE_FORCE = 5.0
@export var FRICTION = 3.0
@export var TURN_SPEED = 0.05
@export var BOUNCE_COEFFICENT = 0.6
@export var BOUNCE_FORCE = 70

# --- STATO GIOCATORE (MODIFICATO) ---
@export var MAX_SHIELD = 100.0
@export var MAX_HEALT = 100.0
@export var SHIELD_REGEN_RATE = 12.0 # Punti scudo al secondo
@export var SHIELD_REGEN_DELAY = 3.0        # Secondi di attesa dopo un colpo

var shield = MAX_SHIELD
var health = MAX_HEALT

var time_since_last_hit = 0.0

#var currentSpeed = 0.0
#var isDashing = false
var can_be_hit = true
var fire_rate = 0.05
var time_since_last_shot = 0.0

func _ready():
	add_to_group("player")
	setup_trail()
	# Inizializzazione UI al boot
	_sync_ui()

func _physics_process(delta):
	var parent = get_parent()
	if parent and parent.get("isGameOver") == true: return
	
	time_since_last_shot += delta
	time_since_last_hit += delta

	# --- LOGICA RIGENERAZIONE SCUDO ---
	if time_since_last_hit >= SHIELD_REGEN_DELAY and shield < MAX_SHIELD:
		shield = move_toward(shield, MAX_SHIELD, SHIELD_REGEN_RATE * delta)
		_sync_ui()

	# 1. ROTAZIONE
	var rot_dir = 0
	if Input.is_action_pressed("ui_left"): rot_dir -= 1
	elif Input.is_action_pressed("ui_right"): rot_dir += 1
	rotation += rot_dir * TURN_SPEED

	# 2. ACCELERAZIONE E GESTIONE SCIA
	#if not isDashing:
	if Input.is_action_pressed("ui_up"):
		velocity += Vector2.from_angle(rotation) * ACCELERATION
		velocity = velocity.limit_length(MAX_SPEED)
		trail_particles.emitting = true 
		trail_particles.tangential_accel_min = -abs(rot_dir * 150)
		trail_particles.tangential_accel_max = abs(rot_dir * 150)
	elif Input.is_action_pressed("ui_down"):
		velocity = velocity.move_toward(Vector2.ZERO, BRAKE_FORCE)
		trail_particles.emitting = false            
	else:
		velocity = velocity.move_toward(Vector2.ZERO, FRICTION)
		trail_particles.emitting = false 
		
		#currentSpeed = velocity.length()

	# 3. SPARO
	if Input.is_action_pressed("ui_space"):
		if time_since_last_shot >= fire_rate:
			fire_bullet()
			time_since_last_shot = 0.0

	# 4. MOVIMENTO
	move_and_slide()    
	
	# 5. COLLISIONE
	if get_slide_collision_count() > 0:
		var collision = get_last_slide_collision()
		velocity = velocity.bounce(collision.get_normal()) * BOUNCE_COEFFICENT
		velocity += collision.get_normal() * BOUNCE_FORCE
		if get_parent().has_method("apply_elastic_impact"):
			get_parent().apply_elastic_impact(collision.get_position(), velocity.length())

# --- NUOVA FUNZIONE DI SINCRONIZZAZIONE ---
func _sync_ui():
	if get_parent().has_method("update_ui"):
		# Passiamo SEMPRE due argomenti: salute e scudo
		get_parent().update_ui(health, shield)

#func take_damage(amount):
#	if not can_be_hit: return
#	time_since_last_hit = 0.0
#	can_be_hit = false
#	
#	# Calcolo danno scudo vs vita
#	if shield > 0:
#		var damage_to_shield = min(shield, amount)
#		shield -= damage_to_shield
#		amount -= damage_to_shield
#		modulate = Color.CYAN # Flash azzurro per lo scudo
#	
#	if amount > 0:
#		health -= amount
#		modulate = Color.MAGENTA # Flash magenta per la vita
#	
#	_sync_ui()
#	
#	if health <= 0:
#		die()
#	else:
#		await get_tree().create_timer(0.15).timeout
#		can_be_hit = true
#		modulate = Color.WHITE

func take_damage(amount):
	if not can_be_hit: return
	
	#spawn_explosion()
	time_since_last_hit = 0.0
	can_be_hit = false
	
	# --- EFFETTO LAMPEGGIO ARCADE ---
	# Usiamo valori alti (es. 10) per creare un bianco brillante (Glow)
	var flash_color = Color(10, 10, 10, 1) 
	modulate = flash_color
	
	# Creiamo un Tween per far tornare il colore a bianco normale (1,1,1,1)
	var tween = create_tween()
	tween.tween_property(self, "modulate", Color.WHITE, 0.1)
	
	# Calcolo danno scudo vs vita
	if shield > 0:
		var damage_to_shield = min(shield, amount)
		shield -= damage_to_shield
		amount -= damage_to_shield
		# Se vuoi un feedback diverso per lo scudo, usa un azzurro brillante
		# flash_color = Color(0, 10, 10, 1) 
	
	if amount > 0:
		health -= amount
	
	_sync_ui()
	
	if health <= 0:
		die()
	else:
		# Tempo di invulnerabilità
		await get_tree().create_timer(0.2).timeout
		can_be_hit = true

func die():
	velocity = Vector2.ZERO
	visible = false
	trail_particles.emitting = false
	if get_parent().has_method("game_over"): get_parent().game_over()
	set_physics_process(false)

func fire_bullet():
	if not front_bullet_scene: return
	var b = front_bullet_scene.instantiate()
	b.global_position = muzzle.global_position
	b.global_rotation = muzzle.global_rotation
	get_parent().add_child(b)
	shoot_sound.pitch_scale = randf_range(0.9, 1.1)
	shoot_sound.play()

func setup_trail():
	trail_particles = CPUParticles2D.new()
	add_child(trail_particles)
	
	var trail_texture = GradientTexture2D.new()
	trail_texture.fill = GradientTexture2D.FILL_RADIAL
	trail_texture.fill_from = Vector2(0.5, 0.5)
	trail_texture.fill_to = Vector2(0.8, 0.8)
	var g = Gradient.new()
	g.set_color(0, Color.WHITE) 
	g.set_color(1, Color(1, 1, 1, 0)) 
	trail_texture.gradient = g
	trail_texture.width = 40
	trail_texture.height = 40
	trail_particles.texture = trail_texture
	
	trail_particles.position = Vector2(-25, 0) 
	trail_particles.amount = 150
	trail_particles.lifetime = 0.4
	trail_particles.local_coords = false       
	trail_particles.spread = 40.0 
	trail_particles.gravity = Vector2.ZERO
	trail_particles.initial_velocity_min = 60.0
	trail_particles.initial_velocity_max = 100.0
	trail_particles.scale_amount_min = 0.2
	trail_particles.scale_amount_max = 0.4
	
	var s_curve = Curve.new()
	s_curve.add_point(Vector2(0, 0.5))
	s_curve.add_point(Vector2(0.5, 1.0))
	s_curve.add_point(Vector2(1, 0))
	trail_particles.scale_amount_curve = s_curve
	
	var grad = Gradient.new()
	grad.set_color(0, Color(1, 1, 0.8, 0.6)) # Giallino bianco tenue
	grad.set_color(1, Color(1, 0.9, 0.5, 0)) # Sfuma verso giallo trasparente
	trail_particles.color_ramp = grad
	trail_particles.emitting = false
	
	
