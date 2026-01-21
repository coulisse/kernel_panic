class_name GameBootstrapper

var parent_scene: Node2D
var map_size: float
var managers: Dictionary
var shop_scene: PackedScene 

func initialize(p_scene: Node2D, p_map_size: float) -> Dictionary:
	"""
	Inizializza tutti i manager e ritorna il dictionary.
	Centralizza TUTTA la logica di setup.
	"""
	parent_scene = p_scene
	map_size = p_map_size
	managers = {
		"level": null,
		"ui": null,
		"audio": null,
		"shader": null,
		"world": null,
		"enemy": null,
		"shop": null,
	}

	_setup_level_manager()
	_setup_ui_manager()
	_setup_audio_manager()
	_setup_shader_manager()
	_setup_world_and_enemy_managers()

	shop_scene = preload("res://scenes/ui/shop.tscn") 

	return managers


func _setup_level_manager():
	managers["level"] = LevelManager.new()
	managers["level"].set_open_shop_callback(Callable(parent_scene, "open_shop"))
	managers["level"].set_load_level_callback(Callable(parent_scene, "_load_level_impl"))
	managers["level"].set_update_enemies_ui_callback(Callable(parent_scene, "_update_enemies_ui"))
	managers["level"].set_get_game_over_overlay_callback(Callable(parent_scene, "get_node").bind("CanvasLayer2/GameOverOverlay"))
	managers["level"].set_get_you_win_overlay_callback(Callable(parent_scene, "get_node").bind("CanvasLayer3/YouWinOverlay"))
	managers["level"].set_get_tree_callback(Callable(parent_scene, "get_tree"))


func _setup_ui_manager():
	managers["ui"] = UIManager.new()
	managers["ui"].set_add_child_callback(Callable(parent_scene, "add_child"))
	managers["ui"].set_get_viewport_callback(Callable(parent_scene, "get_viewport"))
	managers["ui"].set_create_tween_callback(Callable(parent_scene, "create_tween"))
	managers["ui"].set_loading_layer(parent_scene.get_node("LoadingLayer"))


func _setup_audio_manager():
	managers["audio"] = AudioManager.new()
	managers["audio"].set_add_child_callback(Callable(parent_scene, "add_child"))


func _setup_shader_manager():
	var world_material = parent_scene.material as ShaderMaterial
	managers["shader"] = BouncingShaderEffects.new(world_material, Callable(parent_scene, "create_tween"))


func _setup_world_and_enemy_managers():
	# Load enemies first
	var enemyes_scene = _load_enemies_dynamically()

	# World generator
	managers["world"] = WorldGenerator.new()

	# Enemy spawner
	var enemy_spawner_script = load("res://scenes/levels/enemy_spawner.gd")
	managers["enemy"] = enemy_spawner_script.new()
	managers["enemy"].initialize(map_size, enemyes_scene, Callable(parent_scene, "get_noise_val"), Callable(parent_scene, "add_child"), Callable(parent_scene, "get_tree"))
	managers["enemy"].enemy_spawned.connect(parent_scene._on_enemy_spawned)
	managers["enemy"].spawn_complete.connect(parent_scene._on_spawn_complete)


func _load_enemies_dynamically() -> Array:
	"""Estrae la logica di caricamento nemici."""
	var enemyes_scene: Array = []
	var path = "res://scenes/enemy/"
	var dir = DirAccess.open(path)

	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		Log.info(file_name)
		var temp_list: Array = []

		while file_name != "":
			# Filtriamo: deve essere un .tscn e NON deve iniziare con enemy_base
			if (
				!dir.current_is_dir() and file_name.ends_with(".tscn.remap")
				or file_name.ends_with(".tscn")
			):
				if !file_name.begins_with("enemy_base"):
					var full_path = ""
					if file_name.ends_with(".tscn.remap"):
						# Puliamo il nome del file per rimuovere il .remap se presente
						full_path = path + file_name.replace(".remap", "")
					else:
						full_path = path + file_name
					Log.debug("Enemy type loaded: ", full_path)
					temp_list.append(full_path)

			file_name = dir.get_next()

		# Ordiniamo alfabeticamente per mantenere la progressione di difficoltà
		# basata sul nome del file (es. enemy_01, enemy_02...)
		temp_list.sort()

		for p in temp_list:
			enemyes_scene.append(load(p))

		Log.debug("Number of different enemy types: ", enemyes_scene.size())
	else:
		Log.error("Impossible to load enemies")

	return enemyes_scene
