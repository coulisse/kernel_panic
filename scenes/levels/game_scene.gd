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

# Shop 
var _shop_scene: PackedScene
var _shop_instance: Control = null
var _shop_is_open: bool = false

# Gate
var _gate_scene: PackedScene = preload("res://scenes/levels/gate.tscn")
var _gate_instance: Area2D = null
var _enemy_spawn_count: int = 0
var _enemy_kill_count: int = 0
var _gate_exit_to_next_level: bool = false  # Flag per caricare il livello dopo il gate

@onready var touch_controls = $MobileControls
@onready var nav_region = $NavigationRegion2D

func _ready():
	randomize()
	# DisplayServer.is_touchscreen_available() restituisce true se l'emulazione è attiva
	if OS.get_name() == "Android" or DisplayServer.is_touchscreen_available():
		map_size = ProjectSettings.get_setting("custom/general/map_size") * 0.7
		touch_controls.show()
		Log.info("Touch control enabled")
	else:
		map_size = ProjectSettings.get_setting("custom/general/map_size")
		touch_controls.hide()
		Log.info("Touch control disabled")

	Log.debug("Map size: " + str(map_size))

	# Initialize managers via bootstrapper
	var bootstrapper = GameBootstrapper.new()
	managers = bootstrapper.initialize(self, map_size)
	_shop_scene = bootstrapper.shop_scene

	# Register callback so LevelManager can request the next-level sound without direct node refs
	if managers.has("level"):
		managers["level"].set_play_next_level_callback(Callable(self, "_play_next_level_sound"))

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
	var neon_colors = ProjectSettings.get_setting("custom/color_scheme/neon_colors")
	if neon_colors.is_empty():
		neon_colors = PackedColorArray(
			[
				Color(1, 0, 0, 1),  # Rosso
				Color(1, 0.6, 0, 1),  # Arancio
				Color(0, 1, 0, 1),  # Verde
				Color(0, 1, 1, 1),  # Ciano
				Color(0, 0.4, 1, 1),  # Blu
				Color(1, 0, 1, 1),  # Magenta
			]
		)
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
		p_node.scale = Vector2.ONE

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
	managers["enemy"].set_level_data(
		managers["level"].active_level, managers["level"].current_level_index
	)
	managers["enemy"].set_navigation_map(nav_map)

	# Spawn enemies
	var spawned = await managers["enemy"].spawn_enemies()

	if spawned < managers["level"].active_level.enemy_count:
		Log.info("Not valid map (spawn failed). Regenerating map...")
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()
		return false

	managers["ui"].update_enemies_number(spawned)

	# Track enemy count for gate activation
	_enemy_spawn_count = spawned
	_enemy_kill_count = 0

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
	Log.debug("Spawn completed successfully, world ready for play")
	
	# Spawn the gate (hidden initially)
	_spawn_gate()
	
	queue_redraw()
	return true


func _draw():
	if not current_color_scheme:
		return  # Se non è impostato lo schema colori, non disegnare

	var accent_color = current_color_scheme.get_accent_color()

	# Colore dei poligoni della mappa per la sfumatura dei bordi
	#var border_color = current_color_scheme.get_polygon_color()

	#var view_size = get_viewport_rect().size
	#var screen_max = max(view_size.x, view_size.y)

	#var g_dist: float = 700.0
	#var overlap: float = 400.0  # Quanto i bordi si sovrappongono alla mappa

	# Poligoni della mappa
	var poly_color = current_color_scheme.get_polygon_color()
	#var outline_color = current_color_scheme.get_outline_color()
	for i in range(managers["world"].poly_polygons.size()):
		var poly = managers["world"].poly_polygons[i]
		if poly.size() > 2:
			# Se esiste un colore personalizzato usa quello, altrimenti usa poly_color
			var color = (
				managers["world"].poly_polygon_colors[i]
				if i < managers["world"].poly_polygon_colors.size()
				else poly_color
			)
			draw_colored_polygon(poly, color)

	for outline in managers["world"].poly_outlines:
		# Per SQUARE, disegnare solo i boundary outlines
		# Per BUBBLE, disegnare tutti gli outline
		var should_draw = true
		if current_world_mode == LevelData.WorldShapeType.SQUARE:
			should_draw = outline.get("is_boundary", true)

		if should_draw:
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

	create_8_borders()


func update_loading_bar(val: float):
	managers["ui"].update_loading_bar(val)


func get_noise_val(x, y):
	return managers["world"].get_noise_val(x, y)


func find_safe_spawn(must_be_reachable: bool = false) -> Vector2:
	var center = Vector2(map_size / 2, map_size / 2)
	for i in range(500):
		var test_pos = Vector2(randf() * map_size, randf() * map_size)
		if (
			get_noise_val(test_pos.x, test_pos.y)
			< managers["level"].active_level.noise_threshold - 0.1
		):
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
	_enemy_kill_count += 1
	await managers["level"].on_enemy_died()
	_check_gate_activation()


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


func game_over():
	if managers.has("level"):
		managers["level"].game_over()


func victory():
	if managers.has("level"):
		managers["level"].victory()


func _physics_process(_delta):
	# Constraint della camera ai bordi della mappa (opzionale)
	var clamp_camera = ProjectSettings.get_setting("custom/camera/clamp_at_map_borders")
	var camera = get_viewport().get_camera_2d()
	if camera and p_node and clamp_camera:
		var viewport_size = get_viewport().get_visible_rect().size
		var cam_half_width = viewport_size.x / 2.0
		var cam_half_height = viewport_size.y / 2.0

		# La camera segue il giocatore, ma non va oltre i bordi della mappa
		var target_pos = p_node.global_position
		target_pos.x = clamp(target_pos.x, cam_half_width, map_size - cam_half_width)
		target_pos.y = clamp(target_pos.y, cam_half_height, map_size - cam_half_height)
		camera.global_position = target_pos

	# Se il giocatore esiste e l'HUD è pronto, muoviamo la telecamera del radar SOLO se il player ha la mappa
	if p_node and managers["ui"].hud_node:
		var map_cam = managers["ui"].hud_node.find_child("CameraMiniMap", true, false)
		map_cam.global_position = p_node.global_position			


func init_world(p_level: LevelData, is_retry: bool = false):
	# Nascondi il mondo, lascia visibile la loading
	visible = false
	# Reset gate state at level start
	if _gate_instance and is_instance_valid(_gate_instance):
		_gate_instance.queue_free()
	_gate_instance = null
	_gate_exit_to_next_level = false
	if managers.has("ui"):
		managers["ui"].update_gate_timer(0.0, false)
	if managers.has("ui"):
		if managers["ui"].hud_node:
			managers["ui"].hud_node.visible = false
		# Controlla che loading_layer sia valido prima di modificarlo
		if managers["ui"].loading_layer and is_instance_valid(managers["ui"].loading_layer):
			managers["ui"].loading_layer.visible = true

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
	static_body.collision_mask = 0
	add_child(static_body)

	# Clear and setup world generator
	managers["world"].initialize(map_size, nav_reg, static_body)
	managers["world"].clear_world()
	managers["world"].setup_noise(p_level)

	# Generate world
	var world_mode = p_level.world_mode
	var debug_force = ProjectSettings.get_setting("custom/debug/force_world_mode")
	if debug_force != "":
		var force_enum = LevelData.WorldShapeType.get(debug_force.to_upper())
		if force_enum != null:
			world_mode = force_enum
			Log.debug("DEBUG: Forcing world mode to %s" % debug_force)

	current_world_mode = world_mode

	match world_mode:
		LevelData.WorldShapeType.CURVES:
			managers["world"].generate_curve_world(p_level)
		LevelData.WorldShapeType.SQUARE, LevelData.WorldShapeType.HEX, LevelData.WorldShapeType.DIAMONDS:
			managers["world"].generate_poly_world(world_mode, randf_range(25.0, 35.0), p_level)
		LevelData.WorldShapeType.VORONOI:
			managers["world"].generate_voronoi_world(p_level)
		LevelData.WorldShapeType.BUBBLE:
			managers["world"].generate_bubble_world(p_level)

	# Solo al primo tentativo (non retry) aggiorna la barra da 0 a 30
	if not is_retry:
		update_loading_bar(30)

	await get_tree().process_frame

	managers["world"].bake_navigation(world_mode)
	await get_tree().process_frame

	# Solo al primo tentativo aggiorna la barra da 30 a 70
	if not is_retry:
		update_loading_bar(70)
	else:
		Log.debug("Retry attempt - keeping bar at 70%")

	Log.debug("Waiting for spawn attempt...")
	var success = await spawn_game_elements()
	if not success:
		Log.debug("Spawn failed, reseeding noise and restarting init_world (bar stays at 70%)")
		managers["world"].noise.seed = randi()
		init_world.call_deferred(p_level, true)  # ← Passa true per indicare retry
		return

	Log.debug("Spawn succeeded! Now completing loading...")
	update_loading_bar(100)
	Log.debug("Loading bar reached 100%")

	visible = true
	Log.debug("World became visible")
	if managers.has("ui"):
		if managers["ui"].hud_node:
			managers["ui"].hud_node.visible = true
		# Controlla che loading_layer sia valido prima di modificarlo
		if managers["ui"].loading_layer and is_instance_valid(managers["ui"].loading_layer):
			managers["ui"].loading_layer.visible = false
	Log.debug("Loading complete, HUD visible, loading layer hidden")


func create_8_borders() -> void:
	var border_overlap: float = 20.0

	var viewport_size = get_viewport_rect().size
	var half_res_x = viewport_size.x / 2.0
	var half_res_y = viewport_size.y / 2.0

	# Definizione dei dati: [Nome, Posizione, Dimensione]
	var borders = [
		# LATI (Sfumano verso l'interno)
		["Top", Vector2(0, -half_res_y), Vector2(map_size, half_res_y + border_overlap)],
		[
			"Bottom",
			Vector2(0, map_size - border_overlap),
			Vector2(map_size, half_res_y + border_overlap)
		],
		["Left", Vector2(-half_res_x, 0), Vector2(half_res_x + border_overlap, map_size)],
		[
			"Right",
			Vector2(map_size - border_overlap, 0),
			Vector2(half_res_x + border_overlap, map_size)
		],
		# ANGOLI (Esempio: TopLeft sfuma in diagonale verso il centro)
		[
			"TopLeft",
			Vector2(-half_res_x, -half_res_y),
			Vector2(half_res_x + border_overlap, half_res_y + border_overlap)
		],
		[
			"TopRight",
			Vector2(map_size - border_overlap, -half_res_y),
			Vector2(half_res_x + border_overlap, half_res_y + border_overlap)
		],
		[
			"BottomLeft",
			Vector2(-half_res_x, map_size - border_overlap),
			Vector2(half_res_x + border_overlap, half_res_y + border_overlap)
		],
		[
			"BottomRight",
			Vector2(map_size - border_overlap, map_size - border_overlap),
			Vector2(half_res_x + border_overlap, half_res_y + border_overlap)
		]
	]

	var shader_res = load("res://shaders/border_fading.gdshader")
	var mat = ShaderMaterial.new()
	mat.shader = shader_res

	# Mappatura nome bordo -> border_type per lo shader
	var border_type_map = {
		"Top": 0,
		"Bottom": 1,
		"Left": 2,
		"Right": 3,
		"TopLeft": 4,
		"TopRight": 5,
		"BottomLeft": 6,
		"BottomRight": 7
	}

	for data in borders:
		var cr = ColorRect.new()
		cr.name = "Border_" + data[0]
		cr.position = data[1]
		cr.size = data[2]

		# Creiamo un materiale unico per ogni bordo con il giusto border_type
		var border_mat = ShaderMaterial.new()
		border_mat.shader = shader_res
		border_mat.set_shader_parameter("border_type", border_type_map[data[0]])
		border_mat.set_shader_parameter("exponent", 0.25)

		cr.material = border_mat
		add_child(cr)


# Funzione helper per creare Vector2 nel codice
func vec2(x: float, y: float) -> Vector2:
	return Vector2(x, y)


# ============ GATE SYSTEM ============

func _spawn_gate() -> void:
	"""Spawna il gate in una posizione sicura (hidden)."""
	if not _gate_scene:
		Log.warn("Gate scene not loaded")
		return
	
	_gate_instance = _gate_scene.instantiate() as Area2D
	if not _gate_instance:
		Log.warn("Failed to instantiate gate")
		return
	
	# Setup gate
	_gate_instance.setup(self, p_node)
	_gate_instance.gate_entered.connect(_on_gate_entered)
	_gate_instance.gate_timeout.connect(_on_gate_timeout)
	_gate_instance.gate_timer_updated.connect(_on_gate_timer_updated)
	_gate_instance.gate_hidden.connect(_on_gate_hidden)
	
	# Find safe spawn position for gate
	var gate_pos = find_safe_spawn(true)  # Raggiungibile dal player
	
	# Add to scene
	add_child(_gate_instance)
	_gate_instance.deactivate()  # Hidden per default
	Log.debug("Gate spawned at %s (hidden)" % gate_pos)


func _check_gate_activation() -> void:
	"""Controlla se il gate deve essere attivato in base alla % di nemici uccisi."""
	if not _gate_instance or _gate_instance.is_active:
		return
	
	if _enemy_spawn_count == 0:
		return
	
	var kill_percentage = float(_enemy_kill_count) / float(_enemy_spawn_count) * 100.0
	var min_threshold = ProjectSettings.get_setting("custom/gate/unlock_enemy_kill_percentage_min")
	if min_threshold == null:
		min_threshold = 70
	
	var max_threshold = ProjectSettings.get_setting("custom/gate/unlock_enemy_kill_percentage_max")
	if max_threshold == null:
		max_threshold = 80
	
	# Attiva il gate quando la percentuale rientra nella soglia
	if kill_percentage >= min_threshold and kill_percentage <= max_threshold:
		var gate_pos = find_safe_spawn(true)
		_gate_instance.activate(gate_pos)
		Log.debug("Gate activated at %.1f%% enemy kill rate" % kill_percentage)


func _on_gate_entered(gate_position: Vector2) -> void:
	"""Callback quando il player entra nel gate."""
	Log.info("Player entered gate! Opening shop and proceeding to next level...")
	if p_node and p_node.has_method("play_gate_absorb"):
		await p_node.play_gate_absorb(gate_position)
	_gate_exit_to_next_level = true
	open_shop()  # Apri il negozio + carica il livello dopo


func _play_next_level_sound() -> void:
	# Play the AudioStreamPlayer named 'AudioStreamNextLevel' if present, else fallback to managers["audio"]
	await get_tree().create_timer(1.0).timeout
	var s = get_node("AudioStreamNextLevel") as AudioStreamPlayer2D
	if s and s.stream:
		s.play()
		return
	# Fallback to audio manager
	if managers.has("audio") and managers["audio"].has_method("play_one_shot"):
		managers["audio"].play_one_shot("next_level")


func _on_gate_timeout() -> void:
	"""Callback quando il timeout del gate scade."""
	Log.warn("Gate timeout! Enemies enraged!")
	_on_gate_hidden()


func _on_gate_timer_updated(time_left: float) -> void:
	if managers.has("ui"):
		managers["ui"].update_gate_timer(time_left, true)


func _on_gate_hidden() -> void:
	if managers.has("ui"):
		managers["ui"].update_gate_timer(0.0, false)



func open_shop() -> void:
	if _shop_is_open:
		return

	_shop_is_open = true
	get_tree().paused = true
	var canvas_layer = CanvasLayer.new()
	add_child(canvas_layer)
	_shop_instance = _shop_scene.instantiate() as Control
	_shop_instance.player = p_node 
	canvas_layer.add_child(_shop_instance)
	_shop_instance.set_level_index(managers["level"].current_level_index)
	_shop_instance.set_money(p_node.total_data_money)
	await _shop_instance.shop_closed
	p_node.total_data_money = _shop_instance.get_money()
	p_node._sync_ui()
	_shop_instance.queue_free()
	_shop_instance = null
	_shop_is_open = false


	_update_player_behaviour()

	get_tree().paused = false
	
	# Se il player è entrato via gate, carica il livello successivo
	if _gate_exit_to_next_level:
		_gate_exit_to_next_level = false
		var next_level_index = managers["level"].current_level_index + 1
		Log.info("Loading next level: %d" % next_level_index)
		managers["level"].skip_shop_once = true
		await managers["level"].load_level(next_level_index)

func _update_player_behaviour():

	#minimap visibility
	var container_minimap = managers["ui"].hud_node.find_child("SVPContainerMinimap", true, false)
	var map = p_node.get_core_upgrade(ItemDataCore.CoreType.MAP)
	Log.debug("Updating minimap visibility: map=%s" % map)
	if map:
		container_minimap.show()
	else:
		container_minimap.hide()	

	
