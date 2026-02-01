extends Control


func _ready():
	$MarginContainer/VBoxContainer/ButtonsContainer/StartButton.pressed.connect(_on_start_pressed)
	$MarginContainer/VBoxContainer/ButtonsContainer/SettingsButton.pressed.connect(
		_on_settings_pressed
	)
	$MarginContainer/VBoxContainer/ButtonsContainer/HelpButton.pressed.connect(_on_help_pressed)
	$MarginContainer/VBoxContainer/ButtonsContainer/QuitButton.pressed.connect(_on_quit_pressed)

	# Add Shop button only if debug setting is enabled
	if ProjectSettings.get_setting("custom/debug/shop_on_main_menu", false):
		var buttons_container = $MarginContainer/VBoxContainer/ButtonsContainer
		var shop_button = Button.new()
		shop_button.text = "Shop"
		shop_button.custom_minimum_size = Vector2(0, 60)
		shop_button.size_flags_horizontal = Control.SIZE_FILL
		shop_button.size_flags_vertical = Control.SIZE_EXPAND
		shop_button.theme_type_variation = &"FlatButton"
		shop_button.add_theme_font_size_override("font_size", 28)
		shop_button.flat = true
		shop_button.pressed.connect(_on_shop_pressed)

		# Insert shop button between Settings and Help
		var help_button = buttons_container.get_node("HelpButton")
		buttons_container.add_child(shop_button)
		buttons_container.move_child(
			shop_button, buttons_container.get_children().find(help_button)
		)


func _on_start_pressed():
	get_tree().change_scene_to_file("res://scenes/levels/game_scene.tscn")


func _on_settings_pressed():
	get_tree().change_scene_to_file("res://scenes/ui/settings_menu.tscn")


func _on_shop_pressed():
	var shop_instance = preload("res://scenes/ui/shop.tscn").instantiate()
	get_tree().root.add_child(shop_instance)
	await shop_instance.shop_closed
	shop_instance.queue_free()


func _on_help_pressed():
	get_tree().change_scene_to_file("res://scenes/ui/help.tscn")


func _on_quit_pressed():
	# Questo comando chiude l'applicazione immediatamente
	get_tree().quit()
