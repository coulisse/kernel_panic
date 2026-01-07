extends CharacterBody2D

# --- RISORSE ---
var front_bullet_scene = preload("res://scenes/front_bullet/front_bullet.tscn")

@onready var muzzle = $Muzzle 
@onready var shoot_sound = $ShootSound

var trail_particles: CPUParticles2D

# --- CONFIGURAZIONE MOVIMENTO (Logica Phaser) ---
@export var MAX_SPEED = 400.0
@export var ACCELERATION = 15.0 
@export var BRAKE_FORCE = 15.0
@export var FRICTION = 2.0
@export var TURN_SPEED = 0.12
@export var BOUNCE_COEFFICENT = 0.6
@export var BOUNCE_FORCE = 70

# --- STATO GIOCATORE ---
@export var MAX_SHIELD = 100.0
@export var MAX_HEALT = 100.0
@export var SHIELD_REGEN_RATE = 12.0
@export var SHIELD_REGEN_DELAY = 3.0 

var shield = MAX_SHIELD
var health = MAX_HEALT
var current_speed = 0.0
var time_since_last_hit = 0.0
var can_be_hit = true
var fire_rate = 0.05
var time_since_last_shot = 0.0

var total_data_money: int = 0

func _ready():
	add_to_group("player")
	setup_trail()
	_sync_ui()

func _physics_process(delta):
	var parent = get_parent()
	if parent and parent.get("isGameOver") == true: return
	
	time_since_last_shot += delta
	time_since_last_hit += delta

	# Rigenerazione scudo
	if time_since_last_hit >= SHIELD_REGEN_DELAY and shield < MAX_SHIELD:
		shield = move_toward(shield, MAX_SHIELD, SHIELD_REGEN_RATE * delta)
		_sync_ui()

	# 1. ROTAZIONE
	var rot_dir = 0
	if Input.is_action_pressed("ui_left"): rot_dir -= 1
	elif Input.is_action_pressed("ui_right"): rot_dir += 1
	rotation += rot_dir * TURN_SPEED

	# 2. ACCELERAZIONE E GESTIONE SCIA
	if Input.is_action_pressed("ui_up"):
		current_speed += ACCELERATION
		trail_particles.emitting = true
	elif Input.is_action_pressed("ui_down"):
		current_speed -= BRAKE_FORCE
		trail_particles.emitting = false
	else:
		current_speed = move_toward(current_speed, 0, FRICTION)
		trail_particles.emitting = false
	
	current_speed = clamp(current_speed, 0, MAX_SPEED)
	velocity = Vector2.from_angle(rotation) * current_speed

	# 3. SPARO
	if Input.is_action_pressed("ui_space"):
		if time_since_last_shot >= fire_rate:
			fire_bullet()
			time_since_last_shot = 0.0

	# 4. MOVIMENTO E COLLISIONE
	move_and_slide()
	
	if get_slide_collision_count() > 0:
		var collision = get_last_slide_collision()
		velocity = velocity.bounce(collision.get_normal()) * BOUNCE_COEFFICENT
		velocity += collision.get_normal() * BOUNCE_FORCE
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
	trail_texture.width = 16 # Texture più piccola per meno intensità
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
	trail_particles.amount = 40 # Meno particelle per scia meno solida
	trail_particles.lifetime = 0.3 # Durano meno
	trail_particles.scale_amount_min = 0.1
	trail_particles.scale_amount_max = 0.6
	
	var grad = Gradient.new()
	grad.set_color(0, Color(1, 1, 0.8, 0.6)) # Giallino bianco tenue
	grad.set_color(1, Color(1, 0.9, 0.5, 0)) # Sfuma verso giallo trasparente
	trail_particles.color_ramp = grad
	
	trail_particles.emitting = false

func _sync_ui():
	if get_parent().has_method("update_ui"):
		get_parent().update_ui(health, shield, total_data_money)

func take_damage(amount):
	if not can_be_hit: return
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
		health -= amount
	
	_sync_ui()
	
	if health <= 0:
		die()
	else:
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

func add_data_money(amount: int):
	total_data_money += amount
	
	if has_node("CollectSound"):
		$CollectSound.pitch_scale = randf_range(0.9, 1.1) # Varietà al suono
		$CollectSound.play()
			
	_sync_ui()
	print("Total data money: ", total_data_money)
