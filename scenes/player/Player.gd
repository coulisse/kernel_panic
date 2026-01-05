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

# --- STATO GIOCATORE ---
var currentSpeed = 0.0
var isDashing = false
var health = 100
var can_be_hit = true
var fire_rate = 0.05
var time_since_last_shot = 0.0

func _ready():
	add_to_group("player")
	setup_trail() 
	print("Player: Pronto e attivo nel settore.")

func setup_trail():
	trail_particles = CPUParticles2D.new()
	add_child(trail_particles)
	
	# --- TEXTURE CIRCOLARE ---
	var trail_texture = GradientTexture2D.new()
	trail_texture.fill = GradientTexture2D.FILL_RADIAL
	trail_texture.fill_from = Vector2(0.5, 0.5)
	trail_texture.fill_to = Vector2(0.8, 0.8)
	var g = Gradient.new()
	g.set_color(0, Color.WHITE) 
	g.set_color(1, Color(1, 1, 1, 0)) 
	trail_texture.gradient = g
	trail_texture.width = 32
	trail_texture.height = 32
	trail_particles.texture = trail_texture
	
	trail_particles.position = Vector2(-10, 0) 
	trail_particles.amount = 150
	trail_particles.lifetime = 0.4
	trail_particles.local_coords = false       
	
	# --- ALLARGAMENTO (SPREAD) ---
	# Aumentato lo spread per l'effetto a ventaglio
	trail_particles.spread = 80.0 
	trail_particles.gravity = Vector2.ZERO
	trail_particles.initial_velocity_min = 60.0
	trail_particles.initial_velocity_max = 100.0
	
	# --- DIMENSIONI RIDOTTE ---
	trail_particles.scale_amount_min = 0.1
	trail_particles.scale_amount_max = 0.2
	
	# Curva di scala: partono piccole, si allargano un po' e spariscono
	var s_curve = Curve.new()
	s_curve.add_point(Vector2(0, 0.5))
	s_curve.add_point(Vector2(0.5, 1.0))
	s_curve.add_point(Vector2(1, 0))
	trail_particles.scale_amount_curve = s_curve
	
	var grad = Gradient.new()
	grad.set_color(0, Color(0, 1, 1, 0.6)) # Più trasparente (0.6)
	grad.set_color(1, Color(0, 0.5, 1, 0)) 
	trail_particles.color_ramp = grad
	
	trail_particles.emitting = false

func _physics_process(delta):
	var parent = get_parent()
	if parent and parent.get("isGameOver") == true: return
	
	time_since_last_shot += delta

	# 1. ROTAZIONE
	var rot_dir = 0
	if Input.is_action_pressed("ui_left"): rot_dir -= 1
	elif Input.is_action_pressed("ui_right"): rot_dir += 1
	rotation += rot_dir * TURN_SPEED

	# 2. ACCELERAZIONE E GESTIONE SCIA
	if not isDashing:
		if Input.is_action_pressed("ui_up"):
			velocity += Vector2.from_angle(rotation) * ACCELERATION
			velocity = velocity.limit_length(MAX_SPEED)
			trail_particles.emitting = true 
			
			# Curvatura tangenziale per allargare in sterzata
			trail_particles.tangential_accel_min = -abs(rot_dir * 150)
			trail_particles.tangential_accel_max = abs(rot_dir * 150)
		# --- AGGIUNTA LOGICA FRENATA ---
		elif Input.is_action_pressed("ui_down"):
			velocity = velocity.move_toward(Vector2.ZERO, BRAKE_FORCE)
			trail_particles.emitting = false			
		else:
			velocity = velocity.move_toward(Vector2.ZERO, FRICTION)
			trail_particles.emitting = false 
		
		currentSpeed = velocity.length()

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

func fire_bullet():
	if not front_bullet_scene: return
	var b = front_bullet_scene.instantiate()
	b.global_position = muzzle.global_position
	b.global_rotation = muzzle.global_rotation
	get_parent().add_child(b)
	shoot_sound.pitch_scale = randf_range(0.9, 1.1)
	shoot_sound.play()

func dash():
	isDashing = true
	trail_particles.amount = 300
	velocity = Vector2.from_angle(rotation) * (max(velocity.length(), 200.0) * 2.5)
	await get_tree().create_timer(0.2).timeout
	isDashing = false
	trail_particles.amount = 150

func take_damage(amount):
	if not can_be_hit: return
	health -= amount
	can_be_hit = false
	modulate = Color.MAGENTA
	if get_tree().current_scene.has_method("update_ui"): get_tree().current_scene.update_ui(health)
	if health <= 0: die()
	else:
		await get_tree().create_timer(1.0).timeout
		can_be_hit = true
		modulate = Color.WHITE

func die():
	velocity = Vector2.ZERO
	visible = false
	trail_particles.emitting = false
	if get_parent().has_method("game_over"): get_parent().game_over()
	set_physics_process(false)
