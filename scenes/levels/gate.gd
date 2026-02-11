extends Area2D

signal gate_entered(gate_position: Vector2)  # Emesso quando il player entra nel gate
signal gate_timeout  # Emesso quando il timeout scade e i nemici si buffano
signal gate_activated  # Emesso quando il gate diventa visibile
signal gate_hidden  # Emesso quando il gate è nascosto
signal gate_timer_updated(time_left: float)

var game_scene: Node2D
var player: CharacterBody2D
var is_active: bool = false
var countdown_timer: float = 0.0
var timeout_duration: float = 0.0

@onready var sprite = $Sprite2D
@onready var collision_shape = $CollisionShape2D
@onready var gate_audio_opened = $GateAudioOpened
@onready var gate_audio_closed = $GateAudioClosed
@onready var gate_audio_success = $GateAudioSuccess


func _ready():
	body_entered.connect(_on_body_entered)
	hide()
	is_active = false
	if gate_audio_opened:
		if gate_audio_opened.stream and "loop" in gate_audio_opened.stream:
			gate_audio_opened.stream.loop = true
		gate_audio_opened.stop()


func setup(p_game_scene: Node2D, p_player: CharacterBody2D) -> void:
	game_scene = p_game_scene
	player = p_player
	var timeout_value = ProjectSettings.get_setting(
		"custom/gate/gate_timeout_seconds",
		60.0
	)
	timeout_duration = float(timeout_value)


func activate(spawn_position: Vector2) -> void:
	"""Attiva il gate e lo posiziona nel punto specificato."""
	if is_active:
		return
	
	is_active = true
	countdown_timer = timeout_duration
	global_position = spawn_position
	show()
	if gate_audio_opened and gate_audio_opened.stream:
		gate_audio_opened.play()
	gate_activated.emit()
	Log.debug("Gate activated at %s with %d seconds timeout" % [spawn_position, timeout_duration])


func deactivate() -> void:
	"""Disattiva il gate e lo nasconde."""
	if not is_active:
		return
	
	is_active = false
	countdown_timer = 0.0
	if gate_audio_opened:
		gate_audio_opened.stop()
		
	if gate_audio_closed:
		gate_audio_closed.play()

	hide()
	gate_hidden.emit()


func _process(delta: float) -> void:
	if not is_active:
		return
	
	countdown_timer -= delta
	gate_timer_updated.emit(max(0.0, countdown_timer))
	
	# Se il timeout scade, applica enrage ai nemici
	if countdown_timer <= 0.0:
		_on_timeout()


func _on_body_entered(body: Node) -> void:
	"""Rileva quando il player entra nel gate."""
	if body == player or body.is_in_group("player"):
		if is_active:
			gate_entered.emit(global_position)
			if gate_audio_success:
				gate_audio_success.play()	
			deactivate()
			Log.debug("Player entered gate!")


func _on_timeout() -> void:
	"""Timeout scaduto: applica buff ai nemici."""
	if gate_audio_opened:
		gate_audio_opened.stop()
		
	
	var speed_mult = ProjectSettings.get_setting("custom/gate/enemy_speed_multiplier")
	if speed_mult == null:
		speed_mult = 2.0
	
	var damage_mult = ProjectSettings.get_setting("custom/gate/enemy_damage_multiplier")
	if damage_mult == null:
		damage_mult = 1.5
	
	var range_mult = ProjectSettings.get_setting("custom/gate/enemy_activation_range_multiplier")
	if range_mult == null:
		range_mult = 1.5
	
	# Applica buff a tutti i nemici
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.has_method("apply_enrage"):
			enemy.apply_enrage(speed_mult, damage_mult, range_mult)
	
	gate_timeout.emit()
	deactivate()
	Log.debug("Gate timeout! Enemies enraged: speed=%.1fx, damage=%.1fx, range=%.1fx" % [speed_mult, damage_mult, range_mult])
