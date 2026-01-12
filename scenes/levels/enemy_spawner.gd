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
var parent_scene: Node2D

signal enemy_spawned(enemy: Node)
signal spawn_complete(count: int)


func initialize(p_map_size: float, p_enemy_scenes: Array, p_parent: Node2D):
	map_size = p_map_size
	enemy_scenes = p_enemy_scenes.duplicate()
	parent_scene = p_parent


func set_player(player: CharacterBody2D):
	p_node = player


func set_level_data(level: LevelData, level_index: int):
	active_level = level
	current_level_index = level_index


func set_navigation_map(map: RID):
	nav_map = map


func get_noise_val(x: float, y: float) -> float:
	# Delegate to parent scene
	if parent_scene and parent_scene.has_method("get_noise_val"):
		return parent_scene.get_noise_val(x, y)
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

	while spawned_count < active_level.enemy_count and attempts < active_level.enemy_count * 100:
		attempts += 1
		var max_enemy_index = clampi(current_level_index, 0, enemy_scenes.size() - 1)
		var test_pos = Vector2(randf() * map_size, randf() * map_size)

		if get_noise_val(test_pos.x, test_pos.y) >= active_level.noise_threshold - 0.1:
			continue

		var path = NavigationServer2D.map_get_path(nav_map, test_pos, p_node.global_position, true)

		if path.size() >= 2:
			var last_point = path[path.size() - 1]
			var actual_nav_start = path[0]

			if last_point.distance_to(p_node.global_position) < 50.0:
				if test_pos.distance_to(p_node.global_position) < map_size * 0.15:
					continue

				debug_paths.append(path)
				var random_index = int(pow(randf(), 0.5) * (max_enemy_index + 1))
				random_index = clampi(random_index, 0, max_enemy_index)

				if random_index < enemy_scenes.size():
					var e = enemy_scenes[random_index].instantiate()
					e.add_to_group("enemies")
					parent_scene.add_child(e)
					e.global_position = actual_nav_start
					spawned_count += 1
					enemy_spawned.emit(e)

		if attempts % 50 == 0:
			await parent_scene.get_tree().process_frame

	spawn_complete.emit(spawned_count)
	last_spawn_attempts = attempts
	return spawned_count


func clear():
	debug_paths.clear()
	spawned_count = 0
	last_spawn_attempts = 0
