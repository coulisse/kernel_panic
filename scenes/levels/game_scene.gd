extends Node2D

var debug_paths: Array = []  # Per disegnare i percorsi di debug
var map_size: float = 0.0
var p_node: CharacterBody2D
var player_scene = preload("res://scenes/player/player.tscn")
var static_body: StaticBody2D

# Managers dictionary - initialized by GameBootstrapper
var managers: Dictionary = {}

@onready var touch_controls = $MobileControls
@onready var nav_region = $NavigationRegion2D


func _ready():
	# DisplayServer.is_touchscreen_available() restituisce true se l'emulazione è attiva
	if OS.get_name() == "Android" or DisplayServer.is_touchscreen_available():
		map_size = ProjectSettings.get_setting("global/map_size", 3000.0) * 0.7
		touch_controls.show()
		Log.info("Touch control enabled")
	else:
		map_size = ProjectSettings.get_setting("global/map_size", 3000.0)
		touch_controls.hide()
		Log.info("Touch control disabled")

	Log.debug("Map size: " + str(map_size))

	# Initialize managers via bootstrapper
	var bootstrapper = GameBootstrapper.new()
	managers = bootstrapper.initialize(self, map_size)
	
	managers["level"].generate_levels_from_settings()
	await managers["level"].load_level(0)

func apply_elastic_impact(impact_pos: Vector2, impact_force: float):
	if managers["shader"]:
		managers["shader"].apply_elastic_impact(impact_pos, impact_force)


func _load_level_impl(p_level: LevelData, index: int):
	update_loading_bar(0.1)
	var _trans_layer = await managers["ui"].play_transition_animation(p_level.level_name)

	managers["audio"].play_level_music()  # <--- La musica parte qui!

	await init_world(p_level)

	# --- RIPRODUZIONE AUDIO "GO GO GO!" ---
	if index == 0:
		managers["audio"].play_gogogo_sound()

	if managers["ui"].hud_node:
		var bar = managers["ui"].loading_layer.find_child("LoadingBar", true, false)
		if bar:
			bar.visible = false
		managers["ui"].update_level_number(index + 1)

	await managers["ui"].play_fade_in()


func init_world(p_level: LevelData):
	if is_instance_valid(static_body):
		static_body.get_parent().remove_child(static_body)
		static_body.queue_free()

	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()

	for money in get_tree().get_nodes_in_group("money"):
		money.queue_free()

	debug_paths.clear()

	var nav_reg = $NavigationRegion2D
	nav_reg.navigation_polygon = null

	static_body = StaticBody2D.new()
	static_body.add_to_group("walls")
	static_body.collision_layer = 1
	add_child(static_body)

	# Clear and setup world generator
	managers["world"].initialize(map_size, nav_reg, static_body)
	managers["world"].clear_world()
	managers["world"].setup_noise(p_level)

	# Generate world
	match p_level.world_mode:
		LevelData.WorldShapeType.CURVES:
			managers["world"].generate_curve_world(p_level)
		LevelData.WorldShapeType.SQUARE, LevelData.WorldShapeType.HEX:
			managers["world"].generate_poly_world(
				p_level.world_mode, randf_range(20.0, 30.0), p_level
			)

	update_loading_bar(30)
	await get_tree().process_frame

	# Bake navigation mesh
	managers["world"].bake_navigation(p_level.world_mode)
	await get_tree().process_frame

	update_loading_bar(70)
	await spawn_game_elements()
	update_loading_bar(100)


func spawn_game_elements():
	# 1. POSIZIONAMENTO
	Log.info("Spawning elements...")
	var p_pos = find_safe_spawn(true)

	# 2. GESTIONE NODO GIOCATORE
	if not p_node:
		# È il primo avvio del gioco
		p_node = player_scene.instantiate()
		add_child(p_node)
	else:
		# Il giocatore esiste già, lo resettiamo visivamente
		p_node.restore_shield()
		p_node.show()
		p_node.set_physics_process(true)
		# Se avevi effetti di trasparenza o colori, resettali
		p_node.modulate = Color.WHITE

	p_node.global_position = p_pos
	# 3. GESTIONE UI (L'HUD DEVE ESISTERE)
	if not managers["ui"].hud_node:
		managers["ui"].create_ui()  # Crea l'HUD se è sparito
	else:
		# Se l'HUD esiste, forziamo il refresh dei dati
		p_node._sync_ui()

		# RICOLLEGA LA MINIMAPPA
		# Spesso la minimappa perde il riferimento al mondo quando cambi livello
		var svp_minimap = managers["ui"].hud_node.find_child("SVPMinimap", true, false)
		if svp_minimap:
			svp_minimap.world_2d = get_world_2d()
	# 4. ORDINE DI DISEGNO (Z-INDEX)
	# Assicurati che l'astronave non finisca "sotto" la grafica del mondo
	get_viewport().canvas_cull_mask = 1 + 2
	p_node.z_index = 10

	# Forza l'aggiornamento dell'HUD con i valori attuali
	if p_node.has_method("_sync_ui"):
		p_node._sync_ui()

	# Setup EnemySpawner
	var nav_map = get_world_2d().get_navigation_map()
	managers["enemy"].set_player(p_node)
	managers["enemy"].set_level_data(managers["level"].active_level, managers["level"].current_level_index)
	managers["enemy"].set_navigation_map(nav_map)

	# Spawn enemies
	var spawned = await managers["enemy"].spawn_enemies()

	if spawned < managers["level"].active_level.enemy_count:
		Log.info("Not valid map (spawn failed). Regenerating map...")
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()

		managers["world"].noise.seed = randi()
		init_world.call_deferred(managers["level"].active_level)
		return

	managers["ui"].update_enemies_number(spawned)

	# Copy debug paths for drawing
	debug_paths = managers["enemy"].debug_paths.duplicate()

	Log.info(
		(
			"Spawned OK: "
			+ str(spawned)
			+ ", enemies after "
			+ str(managers["enemy"].last_spawn_attempts)
			+ " attempts"
		)
	)
	queue_redraw()


func _draw():
	var wall_color = Color(0.04, 0.04, 0.15)
	var black = Color.BLACK

	var view_size = get_viewport_rect().size
	var screen_max = max(view_size.x, view_size.y)

	var g_dist: float = 700.0
	var margin: float = screen_max * 2.0

	# Rettangoli sfumati (bordi della mappa)
	draw_primitive(
		PackedVector2Array(
			[Vector2(0, -g_dist), Vector2(map_size, -g_dist), Vector2(map_size, 0), Vector2(0, 0)]
		),
		PackedColorArray([black, black, wall_color, wall_color]),
		PackedVector2Array()
	)
	draw_rect(Rect2(0, -margin, map_size, margin - g_dist), black)

	draw_primitive(
		PackedVector2Array(
			[
				Vector2(0, map_size),
				Vector2(map_size, map_size),
				Vector2(map_size, map_size + g_dist),
				Vector2(0, map_size + g_dist)
			]
		),
		PackedColorArray([wall_color, wall_color, black, black]),
		PackedVector2Array()
	)
	draw_rect(Rect2(0, map_size + g_dist, map_size, margin), black)

	draw_primitive(
		PackedVector2Array(
			[Vector2(-g_dist, 0), Vector2(0, 0), Vector2(0, map_size), Vector2(-g_dist, map_size)]
		),
		PackedColorArray([black, wall_color, wall_color, black]),
		PackedVector2Array()
	)
	draw_rect(Rect2(-margin, 0, margin - g_dist, map_size), black)

	draw_primitive(
		PackedVector2Array(
			[
				Vector2(map_size, 0),
				Vector2(map_size + g_dist, 0),
				Vector2(map_size + g_dist, map_size),
				Vector2(map_size, map_size)
			]
		),
		PackedColorArray([wall_color, black, black, wall_color]),
		PackedVector2Array()
	)
	draw_rect(Rect2(map_size + g_dist, 0, margin, map_size), black)

	# Angoli
	draw_primitive(
		PackedVector2Array(
			[Vector2(-g_dist, -g_dist), Vector2(0, -g_dist), Vector2(0, 0), Vector2(-g_dist, 0)]
		),
		PackedColorArray([black, black, wall_color, black]),
		PackedVector2Array()
	)
	draw_primitive(
		PackedVector2Array(
			[
				Vector2(map_size, -g_dist),
				Vector2(map_size + g_dist, -g_dist),
				Vector2(map_size + g_dist, 0),
				Vector2(map_size, 0)
			]
		),
		PackedColorArray([black, black, black, wall_color]),
		PackedVector2Array()
	)
	draw_primitive(
		PackedVector2Array(
			[
				Vector2(-g_dist, map_size),
				Vector2(0, map_size),
				Vector2(0, map_size + g_dist),
				Vector2(-g_dist, map_size + g_dist)
			]
		),
		PackedColorArray([black, wall_color, black, black]),
		PackedVector2Array()
	)
	draw_primitive(
		PackedVector2Array(
			[
				Vector2(map_size, map_size),
				Vector2(map_size + g_dist, map_size),
				Vector2(map_size + g_dist, map_size + g_dist),
				Vector2(map_size, map_size + g_dist)
			]
		),
		PackedColorArray([wall_color, black, black, black]),
		PackedVector2Array()
	)

	draw_rect(Rect2(-margin, -margin, margin, margin - g_dist), black)
	draw_rect(Rect2(map_size + g_dist, -margin, margin, margin), black)
	draw_rect(Rect2(-margin, map_size + g_dist, margin, margin), black)
	draw_rect(Rect2(map_size, map_size + g_dist, margin, margin), black)

	# Poligoni (combinati in un unico loop)
	for poly in managers["world"].poly_polygons:
		if poly.size() > 2:
			draw_colored_polygon(poly, Color(0.13, 0.0, 0.27, 0.6))

	for outline in managers["world"].poly_outlines:
		draw_polyline(outline["points"], outline["color"], outline["width"])

	# Curve world
	for p in managers["world"].curve_polygons:
		if p.size() >= 3:
			var indices = Geometry2D.triangulate_polygon(p)
			if indices.size() > 0:
				draw_colored_polygon(p, wall_color)
			else:
				draw_polyline(p, wall_color, 1.0)

	for s in managers["world"].curve_segments:
		draw_line(s[0], s[1], Color.CYAN, 3.0)


func update_loading_bar(val: float):
	managers["ui"].update_loading_bar(val)


func get_noise_val(x, y):
	return managers["world"].get_noise_val(x, y)


func find_safe_spawn(must_be_reachable: bool = false) -> Vector2:
	var center = Vector2(map_size / 2, map_size / 2)
	for i in range(500):
		var test_pos = Vector2(randf() * map_size, randf() * map_size)
		if get_noise_val(test_pos.x, test_pos.y) < managers["level"].active_level.noise_threshold - 0.1:
			if not must_be_reachable:
				return test_pos

			# Verifica se il punto può raggiungere il centro della mappa
			var path = NavigationServer2D.map_get_path(
				get_world_2d().get_navigation_map(), test_pos, center, true
			)
			if path.size() > 0:
				return test_pos
	return center


func enemy_died():
	await managers["level"].on_enemy_died()


func _on_enemy_spawned(_enemy: Node):
	# Callback quando un nemico viene spawnato
	pass


func _on_spawn_complete(_count: int):
	# Callback quando lo spawn è completato
	pass


func _update_enemies_ui(count: int):
	managers["ui"].update_enemies_number(count)


func update_ui(hp: float, shd: float, data_money: int):
	managers["ui"].update_ui(hp, shd, data_money)


func handle_death():
	managers["level"].game_over()


func game_over():
	managers["level"].game_over()


func victory():
	managers["level"].victory()


func _physics_process(_delta):
	# Se il giocatore esiste e l'HUD è pronto, muoviamo la telecamera del radar
	if p_node and managers["ui"].hud_node:
		var map_cam = managers["ui"].hud_node.find_child("CameraMiniMap", true, false)
		if map_cam:
			# Forza la telecamera della minimappa a seguire il giocatore
			map_cam.global_position = p_node.global_position
