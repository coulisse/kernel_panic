extends CanvasLayer

@onready var health_bar = $Control/VBoxContainer/HealthBar
@onready var shield_bar = $Control/VBoxContainer/ShieldBar
@onready var level_number = $VBoxContainer/LevelNumber
@onready var enemies_label = $VBoxContainer/EnemyCountLabel
@onready var data_number = $Control/VBoxContainer/DataNumber
@onready var gate_timer_label = $Control/GateTimerLabel

@export var core_red_shake_strength: float = 18.0
@export var core_red_shake_duration: float = 0.38
var _core_red_active: bool = false


func update_health(hp_value: float):
	if health_bar:
		create_tween().tween_property(health_bar, "value", hp_value, 0.2)

		# Logica Colore: Rossa sotto il 35%, Bianca sopra
		if hp_value < 35:
			health_bar.modulate = Color(1, 0.2, 0.2, 1.0)  # Rosso Allarme
			if not _core_red_active:
				_core_red_active = true
				var player = get_tree().get_first_node_in_group("player")
				if player and player.has_method("apply_screen_shake"):
					player.apply_screen_shake(core_red_shake_strength, core_red_shake_duration)
		else:
			health_bar.modulate = Color(1, 1, 1, 0.7)  # Bianco Neutro Soft
			_core_red_active = false


func update_shield(shd_value: float):
	if shield_bar:
		create_tween().tween_property(shield_bar, "value", shd_value, 0.1)

		# Logica Colore: Gialla/Arancio sotto il 25%
		if shd_value < 25:
			shield_bar.modulate = Color(1, 0.8, 0, 1.0)  # Giallo Allarme
		else:
			shield_bar.modulate = Color(1, 1, 1, 1.0)  # Azzurro base (da TSCN)


func update_enemies_number(number: int):
	enemies_label.text = "HOSTILES: " + str(number) if number > 0 else "CLEARED"


func update_level_number(number: int):
	level_number.text = "SECTOR %02d" % number


func update_data_money(number: int):
	data_number.text = "%010d" % number + " [ kb ]"


func update_gate_timer(time_left: float, is_visible: bool) -> void:
	if not gate_timer_label:
		return
	if is_visible:
		gate_timer_label.visible = true
		gate_timer_label.text = "GATE %0.1f" % max(0.0, time_left)
	else:
		gate_timer_label.visible = false
		gate_timer_label.text = ""
