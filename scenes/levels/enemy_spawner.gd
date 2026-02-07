extends Node

class_name EnemySpawner

var enemy_scenes: Array = []
var debug_paths: Array = []
var spawned_count: int = 0
var last_spawn_attempts: int = 0

var p_node: CharacterBody2D
var nav_map: RID
var map_size: float
var active_level: LevelData
var current_level_index: int = 0
var static_body: StaticBody2D

# Callbacks
var get_noise_val_callback: Callable
var add_child_callback: Callable
var get_tree_callback: Callable

signal enemy_spawned(enemy: Node)
signal spawn_complete(count: int)


func initialize(p_map_size: float, p_enemy_scenes: Array, p_get_noise_val_callback: Callable, p_add_child_callback: Callable, p_get_tree_callback: Callable):
	map_size = p_map_size
	enemy_scenes = p_enemy_scenes.duplicate()
	get_noise_val_callback = p_get_noise_val_callback
	add_child_callback = p_add_child_callback
	get_tree_callback = p_get_tree_callback


func set_player(player: CharacterBody2D):
	p_node = player


func set_level_data(level: LevelData, level_index: int):
	active_level = level
	current_level_index = level_index


func set_navigation_map(map: RID):
	nav_map = map


func _apply_level_scaling(enemy: Node) -> void:
	var growth = ProjectSettings.get_setting("custom/general/enemy_health_growth", 0.12)
	if growth <= 0:
		return
	var multiplier = 1.0 + (current_level_index * growth)
	if multiplier <= 1.0:
		return
	for p in enemy.get_property_list():
		if typeof(p) == TYPE_DICTIONARY and p.has("name") and p["name"] == "health":
			enemy.health = int(ceil(enemy.health * multiplier))
			break


func get_noise_val(x: float, y: float) -> float:
	# Delegate to parent scene
	if get_noise_val_callback:
		return get_noise_val_callback.call(x, y)
	return 0.0


func find_safe_spawn(must_be_reachable: bool = false) -> Vector2:
	var center = Vector2(map_size / 2, map_size / 2)
	for i in range(500):
		var test_pos = Vector2(randf() * map_size, randf() * map_size)
		if get_noise_val(test_pos.x, test_pos.y) < active_level.noise_threshold - 0.1:
			if not must_be_reachable:
				return test_pos

			var path = NavigationServer2D.map_get_path(nav_map, test_pos, center, true)
			if path.size() > 0:
				return test_pos
	return center


func spawn_enemies() -> int:
	if not is_instance_valid(p_node):
		push_error("EnemySpawner: Player node not set or invalid")
		return 0

	if enemy_scenes.is_empty():
		push_error("EnemySpawner: No enemy scenes available")
		return 0

	debug_paths.clear()
	spawned_count = 0
	var attempts = 0
	var noise_valid_count = 0
	var path_valid_count = 0
	var distance_valid_count = 0
	var player_pos = p_node.global_position
	var noise_reject_count = 0
	var path_reject_count = 0
	var distance_reject_count = 0
	var proximity_reject_count = 0
	var bounds_reject_count = 0
	var enemy_overlap_reject_count = 0
	var min_spawn_distance_between_enemies = 65.0  # 2 * enemy radius (30) + small buffer

	(
		Log
		. debug(
			(
				"Spawn_enemies: Starting, need %d enemies, limit %d attempts | Player at: %.1f,%.1f | Noise threshold: %.2f"
				% [
					active_level.enemy_count,
					active_level.enemy_count * 100,
					player_pos.x,
					player_pos.y,
					active_level.noise_threshold
				]
			)
		)
	)

	while spawned_count < active_level.enemy_count and attempts < active_level.enemy_count * 100:
		attempts += 1
		var max_enemy_index = clampi(current_level_index, 0, enemy_scenes.size() - 1)
		var test_pos = Vector2(randf() * map_size, randf() * map_size)

		var noise_val = get_noise_val(test_pos.x, test_pos.y)
		if noise_val > active_level.noise_threshold - 0.1:
			noise_reject_count += 1
			continue

		noise_valid_count += 1
		var path = NavigationServer2D.map_get_path(nav_map, test_pos, player_pos, true)

		if path.size() >= 2:
			path_valid_count += 1
			var last_point = path[path.size() - 1]
			var actual_nav_start = path[0]
			var distance_to_player = last_point.distance_to(player_pos)

			# Controlla che il punto di spawn non sia stato riaggiustato dal NavigationServer
			# Se actual_nav_start è molto diverso da test_pos, significa test_pos era in uno spazio invalido
			var nav_adjustment = actual_nav_start.distance_to(test_pos)
			if nav_adjustment > 10.0:
				# NavigationServer ha dovuto spostare il punto, significa era dentro un obstacle
				path_reject_count += 1
				continue

			if distance_to_player < 50.0:
				distance_valid_count += 1
				var spawn_distance = test_pos.distance_to(player_pos)
				var min_spawn_distance = map_size * 0.15

				if spawn_distance < min_spawn_distance:
					proximity_reject_count += 1
					continue

				# Validazione finale: il punto di spawn (actual_nav_start) deve essere dentro i limiti della mappa
				if (
					actual_nav_start.x < 0
					or actual_nav_start.x > map_size
					or actual_nav_start.y < 0
					or actual_nav_start.y > map_size
				):
					bounds_reject_count += 1
					continue

				# Controlla distanza da altri nemici già spawnati per evitare sovrapposizioni
				var enemies_in_world = get_tree_callback.call().get_nodes_in_group("enemies") if get_tree_callback else []
				var has_nearby_enemy = false
				for existing_enemy in enemies_in_world:
					if is_instance_valid(existing_enemy):
						var distance_to_enemy = actual_nav_start.distance_to(
							existing_enemy.global_position
						)
						if distance_to_enemy < min_spawn_distance_between_enemies:
							has_nearby_enemy = true
							break

				if has_nearby_enemy:
					enemy_overlap_reject_count += 1
					continue

				debug_paths.append(path)
				var random_index = int(pow(randf(), 0.5) * (max_enemy_index + 1))
				random_index = clampi(random_index, 0, max_enemy_index)

				if random_index < enemy_scenes.size():
					var e = enemy_scenes[random_index].instantiate()
					e.add_to_group("enemies")
					_apply_level_scaling(e)
					if add_child_callback:
						add_child_callback.call(e)
					e.global_position = actual_nav_start
					spawned_count += 1
					enemy_spawned.emit(e)
			else:
				distance_reject_count += 1
		else:
			path_reject_count += 1

		if attempts % 50 == 0:
			if get_tree_callback:
				await get_tree_callback.call().process_frame

	(
		Log
		. debug(
			(
				"Spawn_enemies COMPLETE: spawned=%d, attempts=%d | PASSED: noise=%d, path=%d, distance=%d | REJECTED: noise=%d, path=%d, distance=%d, proximity=%d, bounds=%d, overlap=%d"
				% [
					spawned_count,
					attempts,
					noise_valid_count,
					path_valid_count,
					distance_valid_count,
					noise_reject_count,
					path_reject_count,
					distance_reject_count,
					proximity_reject_count,
					bounds_reject_count,
					enemy_overlap_reject_count,
				]
			)
		)
	)

	spawn_complete.emit(spawned_count)
	last_spawn_attempts = attempts
	return spawned_count


func clear():
	debug_paths.clear()
	spawned_count = 0
	last_spawn_attempts = 0
