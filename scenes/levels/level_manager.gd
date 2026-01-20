class_name LevelManager

var levels: Array[LevelData] = []
var current_level_index: int = 0
var active_level: LevelData
var parent_node: Node
var is_game_over: bool = false


func _init(p_parent: Node):
	parent_node = p_parent


func generate_levels_from_settings():
	var max_levels = ProjectSettings.get_setting("custom/general/max_levels")
	levels.clear()
	var initial_enemyes_number = ProjectSettings.get_setting(
		"custom/general/initial_enemies_number"
	)
	for i in range(max_levels):
		var ld = LevelData.new()
		ld.level_name = "Level " + str(i + 1)
		# Primo livello: numero fisso impostato
		if i == 0:
			ld.enemy_count = initial_enemyes_number
		else:
			# Progressione teorica lineare: initial + (i * initial)
			var theoretical_enemy_count = initial_enemyes_number + (i * initial_enemyes_number)
			# Randomizzazione tra 75% e 100% del numero teorico
			var randomization = randf_range(0.75, 1.25)
			ld.enemy_count = int(theoretical_enemy_count * randomization)
		ld.noise_scale = 550.0 - (i * 40.0)
		ld.noise_threshold = 0.1 + (i * 0.01)
		ld.world_mode = LevelData.WorldShapeType.values().pick_random()
		levels.append(ld)
	Log.info("Levels generated: " + str(levels.size()))


func load_level(index: int) -> bool:
	if index >= levels.size():
		await victory()
		return false

	current_level_index = index
	
	if current_level_index > 0:
		Log.debug("opening shop...")
		if parent_node.has_method("open_shop"):
			await parent_node.open_shop()

	
	active_level = levels[index]

	# Delega al parent per fare il setup del livello
	if parent_node.has_method("_load_level_impl"):
		await parent_node._load_level_impl(active_level, index)

	return true


func on_enemy_died():
	if not is_instance_valid(parent_node):
		return

	await parent_node.get_tree().process_frame

	if not is_instance_valid(parent_node):
		return

	var enemies_number = parent_node.get_tree().get_nodes_in_group("enemies").size()

	if parent_node.has_method("_update_enemies_ui"):
		parent_node._update_enemies_ui(enemies_number)

	if enemies_number == 0:
		# Aspetta 3 secondi prima di procedere
		await parent_node.get_tree().create_timer(3.0).timeout
		if not is_instance_valid(parent_node):
			return
		current_level_index += 1
		load_level(current_level_index)


func game_over():
	is_game_over = true

	var game_over_overlay = parent_node.get_node("CanvasLayer2/GameOverOverlay")
	if game_over_overlay:
		game_over_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		game_over_overlay.visible = true

	await parent_node.get_tree().create_timer(3.0, false).timeout
	parent_node.get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func victory():
	is_game_over = true
	parent_node.get_tree().paused = true

	var you_win_overlay = parent_node.get_node("CanvasLayer3/YouWinOverlay")
	if you_win_overlay:
		you_win_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		you_win_overlay.visible = true

	await parent_node.get_tree().create_timer(3.0, false).timeout
	parent_node.get_tree().paused = false
	parent_node.get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
