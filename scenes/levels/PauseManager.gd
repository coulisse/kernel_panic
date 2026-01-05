extends Node

@onready var pause_overlay = $"../CanvasLayer/PauseOverlay"
var settings_scene = preload("res://scenes/ui/SettingsMenu.tscn") # Verifica il percorso!
var settings_instance: Control = null

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS

func _input(event):
	# Tasto P: Solo pausa visiva
	if event.is_action_pressed("ui_pause"):
		toggle_pause()

	# Tasto ESC: Apre/Chiude i Settings e mette in pausa
	if event.is_action_pressed("ui_settings"): # "ui_cancel" è mappato di default su ESC
		print ("settings")
		toggle_settings()

func toggle_pause():
	# Se i settings sono aperti, li chiudiamo prima di togliere la pausa
	#if is_instance_valid(settings_instance):
	#	settings_instance.queue_free()
	#	settings_instance = null
	
	#get_tree().paused = !get_tree().paused
	#pause_overlay.visible = get_tree().paused
	if is_instance_valid(settings_instance):
		settings_instance.queue_free()
		settings_instance = null
	
	get_tree().paused = !get_tree().paused
	pause_overlay.visible = get_tree().paused
		

func toggle_settings():
	var tree = get_tree()
	# Se i settings sono già aperti, li chiudiamo e riprendiamo il gioco
	if is_instance_valid(settings_instance):
		settings_instance.queue_free()
		settings_instance = null
		tree.paused = false
		return

	# Se non sono aperti, mettiamo in pausa e li spawniamo
	tree.paused = true
	pause_overlay.hide() # Nascondiamo l'overlay di pausa semplice per non sovrapporre

	settings_instance = settings_scene.instantiate()
	settings_instance.settings_closed.connect(func(): settings_instance = null)
	# Lo aggiungiamo al CanvasLayer per essere sopra il gioco
	$"../CanvasLayer".add_child(settings_instance)
