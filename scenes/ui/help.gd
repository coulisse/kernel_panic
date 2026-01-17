extends Node


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	$Background/CenterContainer/VBoxContainer/MarginContainer2/return.pressed.connect(
		_on_back_pressed
	)


func _on_back_pressed():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
