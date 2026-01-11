extends Control


func _ready():
	$MarginContainer/VBoxContainer/ButtonsContainer/StartButton.pressed.connect(_on_start_pressed)
	$MarginContainer/VBoxContainer/ButtonsContainer/SettingsButton.pressed.connect(
		_on_settings_pressed
	)
	$MarginContainer/VBoxContainer/ButtonsContainer/HelpButton.pressed.connect(_on_help_pressed)
	$MarginContainer/VBoxContainer/ButtonsContainer/QuitButton.pressed.connect(_on_quit_pressed)


func _on_start_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/game_scene.tscn")


func _on_settings_pressed():
	get_tree().change_scene_to_file("res://scenes/ui/settings_menu.tscn")


func _on_help_pressed():
	get_tree().change_scene_to_file("res://scenes/ui/help.tscn")


func _on_quit_pressed():
	# Questo comando chiude l'applicazione immediatamente
	get_tree().quit()
