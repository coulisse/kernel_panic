class_name LevelManager

var levels: Array[LevelData] = []
var current_level_index: int = 0
var active_level: LevelData
var is_game_over: bool = false
var is_transitioning_to_next_level: bool = false
var skip_shop_once: bool = false

# Callbacks per decoupling
var open_shop_callback: Callable
var load_level_callback: Callable
var update_enemies_ui_callback: Callable
var get_game_over_overlay_callback: Callable
var get_you_win_overlay_callback: Callable
var get_tree_callback: Callable
var play_next_level_callback: Callable

func set_open_shop_callback(callback: Callable):
	open_shop_callback = callback

func set_load_level_callback(callback: Callable):
	load_level_callback = callback

func set_update_enemies_ui_callback(callback: Callable):
	update_enemies_ui_callback = callback

func set_get_game_over_overlay_callback(callback: Callable):
	get_game_over_overlay_callback = callback

func set_get_you_win_overlay_callback(callback: Callable):
	get_you_win_overlay_callback = callback

func set_get_tree_callback(callback: Callable):
	get_tree_callback = callback

func set_play_next_level_callback(callback: Callable):
	play_next_level_callback = callback


func generate_levels_from_settings():
	var max_levels = ProjectSettings.get_setting("custom/general/max_levels")
	levels.clear()
	var initial_enemyes_number = ProjectSettings.get_setting(
		"custom/general/initial_enemies_number"
	)
	var random_min = ProjectSettings.get_setting("custom/general/enemy_count_random_min", 0.75)
	var random_max = ProjectSettings.get_setting("custom/general/enemy_count_random_max", 1.25)
	var random_low = min(random_min, random_max)
	var random_high = max(random_min, random_max)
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
			var randomization = randf_range(random_low, random_high)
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
	

	active_level = levels[index]

	if current_level_index > 0:
		if skip_shop_once:
			skip_shop_once = false
		else:
			Log.debug("opening shop...")
			if open_shop_callback:
				await open_shop_callback.call()			

	# Delega al parent per fare il setup del livello
	if load_level_callback:
		await load_level_callback.call(active_level, index)

	# Start-of-level invulnerability + white flash
	var player = get_tree_callback.call().get_first_node_in_group("player")
	if player and player.has_method("start_level_invulnerability"):
		player.start_level_invulnerability()



	is_transitioning_to_next_level = false

	return true


func on_enemy_died():
	await get_tree_callback.call().process_frame

	var enemies_number = get_tree_callback.call().get_nodes_in_group("enemies").size()

	if update_enemies_ui_callback:
		update_enemies_ui_callback.call(enemies_number)

	if enemies_number == 0 and not is_transitioning_to_next_level:
		# Trigger next-level audio via callback (keeps LevelManager decoupled from scene nodes)
		if play_next_level_callback:
			play_next_level_callback.call()
		is_transitioning_to_next_level = true
		# Aspetta 3 secondi prima di procedere
		await get_tree_callback.call().create_timer(3.0).timeout
		current_level_index += 1
		load_level(current_level_index)


func game_over():
	is_game_over = true

	var game_over_overlay = get_game_over_overlay_callback.call() if get_game_over_overlay_callback else null
	if game_over_overlay:
		game_over_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		game_over_overlay.visible = true

	await get_tree_callback.call().create_timer(3.0, false).timeout
	get_tree_callback.call().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func victory():
	is_game_over = true
	get_tree_callback.call().paused = true

	var you_win_overlay = get_you_win_overlay_callback.call() if get_you_win_overlay_callback else null
	if you_win_overlay:
		you_win_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		you_win_overlay.visible = true

	await get_tree_callback.call().create_timer(3.0, false).timeout
	get_tree_callback.call().paused = false
	get_tree_callback.call().change_scene_to_file("res://scenes/ui/MainMenu.tscn")
