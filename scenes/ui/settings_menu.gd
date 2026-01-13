extends Control
@warning_ignore("unused_signal")
signal settings_closed

var all_resolutions: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440)
]

var supported_resolutions: Array[Vector2i] = []

@onready
var music_slider = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/GridContainer/Music
@onready
var sfx_slider = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/GridContainer/SFX
@onready
var fullscreen_check = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/GridContainer/FullScreen
@onready
var res_option = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/GridContainer/Resolution
@onready var continue_button = $CenterContainer/PanelContainer/MarginContainer/VBoxContainer/continue


func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

	# Audio setup
	music_slider.value = (
		db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Music"))) * 100
	)
	sfx_slider.value = (
		db_to_linear(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("SFX"))) * 100
	)

	# Filtro risoluzioni supportate
	var screen_res = DisplayServer.screen_get_size()
	res_option.clear()
	for res in all_resolutions:
		if res.x <= screen_res.x and res.y <= screen_res.y:
			supported_resolutions.append(res)
			res_option.add_item(str(res.x) + "x" + str(res.y))

	# Fullscreen status
	var mode = DisplayServer.window_get_mode()
	fullscreen_check.button_pressed = (mode == DisplayServer.WINDOW_MODE_FULLSCREEN)

	# Continue button visibility
	continue_button.visible = (get_tree().current_scene.name == "GameScene")

	# Connections
	music_slider.value_changed.connect(_on_music_changed)
	sfx_slider.value_changed.connect(_on_sfx_changed)
	fullscreen_check.toggled.connect(_on_fullscreen_toggled)
	res_option.item_selected.connect(_on_res_selected)
	$CenterContainer/PanelContainer/MarginContainer/VBoxContainer/return.pressed.connect(
		_on_back_pressed
	)
	continue_button.pressed.connect(_on_continue_pressed)


func _input(event: InputEvent):
	if event.is_action_pressed("ui_accept"):  # Tasto Return/A
		_on_back_pressed()
		get_tree().root.set_input_as_handled()


func _on_res_selected(index: int):
	var target_res = supported_resolutions[index]

	if DisplayServer.window_get_mode() != DisplayServer.WINDOW_MODE_FULLSCREEN:
		# In modalità finestra, ridimensioniamo prima la finestra fisica
		DisplayServer.window_set_size(target_res)
		# Centra la finestra sullo schermo
		get_window().move_to_center()

	# Aggiorna la scala interna per allineare UI e Mouse
	get_window().content_scale_size = target_res

	# Forza la UI a ricalcolare le posizioni
	_trigger_ui_refresh()


func _on_fullscreen_toggled(is_pressed: bool):
	if is_pressed:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		# Applica la risoluzione selezionata per ripristinare la dimensione finestra corretta
		_on_res_selected(res_option.selected)

	_trigger_ui_refresh()


func _trigger_ui_refresh():
	# Aspetta un frame per permettere a Godot di aggiornare i container
	await get_tree().process_frame
	# Forza i nodi Control a ricalcolare i loro minimi e le posizioni
	self.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _on_music_changed(value):
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("Music"), linear_to_db(value / 100.0))


func _on_sfx_changed(value):
	AudioServer.set_bus_volume_db(AudioServer.get_bus_index("SFX"), linear_to_db(value / 100.0))


func _on_back_pressed():
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func _on_continue_pressed():
	if get_tree().current_scene.name == "GameScene":
		get_tree().paused = false
		queue_free()
