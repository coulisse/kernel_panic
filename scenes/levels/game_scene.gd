extends Node2D

var debug_paths: Array = []  # Per disegnare i percorsi di debug
var map_size: float = 0.0
var p_node: CharacterBody2D
var player_scene = preload("res://scenes/player/player.tscn")
var static_body: StaticBody2D

# Managers dictionary - initialized by GameBootstrapper
var managers: Dictionary = {}

# Color scheme for current level
var current_color_scheme: ColorScheme

# Colore casuale scelto per CURVES e SQUARE al caricamento del livello
var world_fill_color: Color = Color.WHITE

# World mode corrente
var current_world_mode: int = 0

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
	
	# Inizializza lo schema colori per questo livello
	current_color_scheme = ColorScheme.new()
	current_color_scheme.initialize(index)
	
	# Scegli un colore casuale dalla palette neon per CURVES e SQUARE
	var neon_colors = ProjectSettings.get_setting("color_scheme/neon_colors", PackedColorArray())
	if neon_colors.is_empty():
		neon_colors = PackedColorArray([
			Color(1, 0, 0, 1),      # Rosso
			Color(1, 0.6, 0, 1),    # Arancio
			Color(0, 1, 0, 1),      # Verde
			Color(0, 1, 1, 1),      # Ciano
			Color(0, 0.4, 1, 1),    # Blu
			Color(1, 0, 1, 1),      # Magenta
		])
	world_fill_color = neon_colors[randi() % neon_colors.size()]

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
	# Debug: check if we should force a specific world mode
	var world_mode = p_level.world_mode
	var debug_force = ProjectSettings.get_setting("global/debug/force_world_mode", "")
	if debug_force != "":
		var force_enum = LevelData.WorldShapeType.get(debug_force.to_upper())
		if force_enum != null:
			world_mode = force_enum
			Log.debug("DEBUG: Forcing world mode to %s" % debug_force)
	
	# Memorizza il world mode corrente per il rendering
	current_world_mode = world_mode
	
	match world_mode:
		LevelData.WorldShapeType.CURVES:
			managers["world"].generate_curve_world(p_level)
		LevelData.WorldShapeType.SQUARE, LevelData.WorldShapeType.HEX, LevelData.WorldShapeType.DIAMONDS:
			managers["world"].generate_poly_world(
				world_mode, randf_range(20.0, 30.0), p_level
			)
		LevelData.WorldShapeType.VORONOI:
			managers["world"].generate_voronoi_world(p_level)

	update_loading_bar(30)
	await get_tree().process_frame

	# Bake navigation mesh
	managers["world"].bake_navigation(world_mode)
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
	if not current_color_scheme:
		return  # Se non è impostato lo schema colori, non disegnare
	
	var wall_color = current_color_scheme.get_wall_color()
	var shadow_color = current_color_scheme.get_shadow_color()
	var accent_color = current_color_scheme.get_accent_color()
	var black = current_color_scheme.get_black()

	var view_size = get_viewport_rect().size
	var screen_max = max(view_size.x, view_size.y)

	var g_dist: float = 700.0
	var margin: float = screen_max * 2.0

	# Disegna i bordi sfumati
	_draw_edge(Vector2(0, -g_dist), Vector2(map_size, 0), black, world_fill_color, true)  # Top
	_draw_edge(Vector2(0, map_size), Vector2(map_size, map_size + g_dist), world_fill_color, black, false)  # Bottom
	_draw_edge(Vector2(-g_dist, 0), Vector2(0, map_size), black, world_fill_color, true)  # Left
	_draw_edge(Vector2(map_size, 0), Vector2(map_size + g_dist, map_size), world_fill_color, black, false)  # Right
	
	# Disegna le ombre esterne
	draw_rect(Rect2(0, -margin, map_size, margin - g_dist), shadow_color)
	draw_rect(Rect2(0, map_size + g_dist, map_size, margin), shadow_color)
	draw_rect(Rect2(-margin, 0, margin - g_dist, map_size), shadow_color)
	draw_rect(Rect2(map_size + g_dist, 0, margin, map_size), shadow_color)
	
	# Disegna i 4 angoli
	_draw_corner(Vector2(-g_dist, -g_dist), Vector2(0, 0), black, world_fill_color, 0)  # Top-left
	_draw_corner(Vector2(map_size, -g_dist), Vector2(map_size + g_dist, 0), black, world_fill_color, 1)  # Top-right
	_draw_corner(Vector2(-g_dist, map_size), Vector2(0, map_size + g_dist), black, world_fill_color, 2)  # Bottom-left
	_draw_corner(Vector2(map_size, map_size), Vector2(map_size + g_dist, map_size + g_dist), black, world_fill_color, 3)  # Bottom-right
	
	# Ombre degli angoli
	draw_rect(Rect2(-margin, -margin, margin, margin - g_dist), shadow_color)
	draw_rect(Rect2(map_size + g_dist, -margin, margin, margin), shadow_color)
	draw_rect(Rect2(-margin, map_size + g_dist, margin, margin), shadow_color)
	draw_rect(Rect2(map_size, map_size + g_dist, margin, margin), shadow_color)

	# Poligoni della mappa
	var poly_color = current_color_scheme.get_polygon_color()
	var outline_color = current_color_scheme.get_outline_color()
	for i in range(managers["world"].poly_polygons.size()):
		var poly = managers["world"].poly_polygons[i]
		if poly.size() > 2:
			# Se esiste un colore personalizzato usa quello, altrimenti usa poly_color
			var color = managers["world"].poly_polygon_colors[i] if i < managers["world"].poly_polygon_colors.size() else poly_color
			draw_colored_polygon(poly, color)

	for outline in managers["world"].poly_outlines:
		draw_polyline(outline["points"], outline["color"], outline["width"])

	# Curve world - colori molto scuri
	var curves_color = world_fill_color.darkened(0.8)
	for p in managers["world"].curve_polygons:
		if p.size() >= 3:
			var indices = Geometry2D.triangulate_polygon(p)
			if indices.size() > 0:
				draw_colored_polygon(p, curves_color)
			else:
				draw_polyline(p, curves_color, 1.0)

	for s in managers["world"].curve_segments:
		draw_line(s[0], s[1], accent_color, 3.0)


func _draw_edge(p1: Vector2, p2: Vector2, color1: Color, color2: Color, vertical: bool):
	"""Helper per disegnare bordi sfumati"""
	if vertical:
		draw_primitive(
			PackedVector2Array([p1, Vector2(p2.x, p1.y), p2, Vector2(p1.x, p2.y)]),
			PackedColorArray([color1, color1, color2, color2]),
			PackedVector2Array()
		)
	else:
		draw_primitive(
			PackedVector2Array([p1, p2, Vector2(p2.x, p1.y), Vector2(p1.x, p1.y)]),
			PackedColorArray([color1, color1, color2, color2]),
			PackedVector2Array()
		)


func _draw_corner(p1: Vector2, p2: Vector2, color1: Color, color2: Color, corner_type: int):
	"""Helper per disegnare angoli con colori variabili"""
	var colors: PackedColorArray
	var points: PackedVector2Array
	
	match corner_type:
		0:  # Top-left
			points = PackedVector2Array([p1, Vector2(p2.x, p1.y), p2, Vector2(p1.x, p2.y)])
			colors = PackedColorArray([color1, color1, color2, color1])
		1:  # Top-right
			points = PackedVector2Array([p1, Vector2(p2.x, p1.y), p2, Vector2(p1.x, p2.y)])
			colors = PackedColorArray([color1, color1, color1, color2])
		2:  # Bottom-left
			points = PackedVector2Array([p1, Vector2(p2.x, p1.y), p2, Vector2(p1.x, p2.y)])
			colors = PackedColorArray([color1, color2, color1, color1])
		3:  # Bottom-right
			points = PackedVector2Array([p1, Vector2(p2.x, p1.y), p2, Vector2(p1.x, p2.y)])
			colors = PackedColorArray([color2, color1, color1, color1])
	
	draw_primitive(points, colors, PackedVector2Array())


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
