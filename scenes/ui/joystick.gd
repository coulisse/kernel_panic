extends Control
@export var max_length = 100.0
@export var deadzone = 5.0
var pos_vector: Vector2 = Vector2.ZERO
var joystick_active = false
var touch_index: int = -1
var fire_touch_index: int = -1
var fire_btn: Node = null
var fire_was_repositioned: bool = false
@onready var knob = $Knob
@onready var base = $Base


func _ready():
	add_to_group("joystick_group")
	_reset_joystick()
	# Assicura che la base sia visibile anche quando il joystick non è attivo
	base.show()

	# Riferimento al pulsante Fire (MobileControls/Control/Fire)
	if get_parent() and get_parent().has_node("Control/Fire"):
		fire_btn = get_parent().get_node("Control/Fire")


func _input(event):
	# Gestione Tocco (Premuto/Rilasciato)
	if event is InputEventScreenTouch:
		if event.pressed:
			# Se il joystick non è attivo, controlla se questo nuovo tocco è vicino alla base
			if not joystick_active:
				# Sposta la base dove l'utente ha toccato (entro i margini del viewport)
				var desired_pos = event.position
				var vp = get_viewport_rect()
				# Se il tocco è nella metà destra, trattalo come tocco per il pulsante di sparo
				if desired_pos.x > vp.size.x * 0.5:
					if fire_btn:
						# Verifica se il touch è dentro il bottone esistente
						var inside = false
						if fire_btn.has_method("get_global_rect"):
							inside = fire_btn.get_global_rect().has_point(desired_pos)
						else:
							# Fallback: usa la texture se disponibile
							var tex_size_f = Vector2.ZERO
							if fire_btn.has_method("get_texture_normal") and fire_btn.texture_normal:
								tex_size_f = fire_btn.texture_normal.get_size()
							if tex_size_f != Vector2.ZERO:
								var rect_pos = fire_btn.global_position - tex_size_f * 0.5
								var rect_f = Rect2(rect_pos, tex_size_f)
								inside = rect_f.has_point(desired_pos)
						# Se il tocco è dentro il bottone, non riposizionarlo: solo premi
						if inside:
							fire_touch_index = event.index
							fire_was_repositioned = false
							Input.action_press("ui_fire")
						else:
							# Altrimenti riposiziona il bottone centrato sul tocco
							var tex_size = Vector2.ZERO
							if fire_btn.has_method("get_texture_normal") and fire_btn.texture_normal:
								tex_size = fire_btn.texture_normal.get_size()
							if tex_size != Vector2.ZERO:
								fire_btn.global_position = desired_pos - tex_size * 0.5
							else:
								fire_btn.global_position = desired_pos
							fire_touch_index = event.index
							fire_was_repositioned = true
							Input.action_press("ui_fire")
					return
				var margin = 20
				desired_pos.x = clamp(desired_pos.x, margin, vp.size.x - margin)
				desired_pos.y = clamp(desired_pos.y, margin, vp.size.y - margin)

				base.global_position = desired_pos
				knob.global_position = desired_pos
				base.visible = true

				joystick_active = true
				touch_index = event.index  # Blocca il joystick su questo dito
		else:
			# Rilascia solo se l'indice del dito corrisponde a quello che ha attivato il joystick
			if event.index == touch_index:
				joystick_active = false
				touch_index = -1
				_reset_joystick()

			# Rilascio del pulsante Fire
			if event.index == fire_touch_index:
				Input.action_release("ui_fire")
				fire_touch_index = -1
				fire_was_repositioned = false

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

		# Se l'utente trascina nella metà destra mentre tiene premuto, aggiorna la posizione del Fire
		# Solo se il fire è stato riposizionato (se il tocco è partito fuori dal bottone)
		if fire_btn and event.index == fire_touch_index and fire_was_repositioned:
			var tex_size = Vector2.ZERO
			if fire_btn.has_method("get_texture_normal") and fire_btn.texture_normal:
				tex_size = fire_btn.texture_normal.get_size()
			if tex_size != Vector2.ZERO:
				fire_btn.global_position = event.position - tex_size * 0.5
			else:
				fire_btn.global_position = event.position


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
	# Mantieni la base sempre visibile
	base.show()


func get_velocity() -> Vector2:
	return pos_vector
