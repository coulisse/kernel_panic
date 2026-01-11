extends Control
@export var max_length = 100.0
@export var deadzone = 5.0
var pos_vector: Vector2 = Vector2.ZERO
var joystick_active = false
var touch_index: int = -1
@onready var knob = $Knob
@onready var base = $Base


func _ready():
	add_to_group("joystick_group")
	_reset_joystick()


func _input(event):
	# Gestione Tocco (Premuto/Rilasciato)
	if event is InputEventScreenTouch:
		if event.pressed:
			# Se il joystick non è attivo, controlla se questo nuovo tocco è vicino alla base
			if not joystick_active:
				var center = base.global_position
				if event.position.distance_to(center) < max_length:
					joystick_active = true
					touch_index = event.index  # Blocca il joystick su questo dito
		else:
			# Rilascia solo se l'indice del dito corrisponde a quello che ha attivato il joystick
			if event.index == touch_index:
				joystick_active = false
				touch_index = -1
				_reset_joystick()

	# Gestione Trascinamento
	if event is InputEventScreenDrag:
		# Muovi il pomello solo se il dito è lo stesso del tocco iniziale
		if joystick_active and event.index == touch_index:
			var center = base.global_position
			var dist = event.position.distance_to(center)

			if dist <= max_length:
				knob.global_position = event.position
			else:
				var angle = center.angle_to_point(event.position)
				knob.global_position.x = center.x + cos(angle) * max_length
				knob.global_position.y = center.y + sin(angle) * max_length

			_calculate_vector()


func _calculate_vector():
	var center = base.global_position
	var diff = knob.global_position - center
	if diff.length() > deadzone:
		pos_vector = diff.normalized() * (min(diff.length(), max_length) / max_length)
	else:
		pos_vector = Vector2.ZERO


func _reset_joystick():
	pos_vector = Vector2.ZERO
	var center = base.global_position
	var tween = create_tween()
	tween.tween_property(knob, "global_position", center, 0.1).set_trans(Tween.TRANS_SINE).set_ease(
		Tween.EASE_OUT
	)


func get_velocity() -> Vector2:
	return pos_vector
