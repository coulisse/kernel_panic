extends Node2D

var debug_paths: Array = []  # Per disegnare i percorsi di debug

# --- CONFIGURAZIONE LIVELLI ---
var current_level_index: int = 0
var levels: Array[LevelData] = []
var active_level: LevelData

var map_size: float = 0.0

# --- STATO GIOCO ---
var is_game_over: bool = false
var p_node: CharacterBody2D

# --- RIFERIMENTI ---s
var player_scene = preload("res://scenes/player/player.tscn")
var hud_scene = preload("res://scenes/ui/hud.tscn")
var gogogo_sound = preload("res://assets/sound/Go Go Go!.wav")
var music_tracks: Array[AudioStream] = []
var music_player: AudioStreamPlayer
var enemyes_scene: Array = []

var hud_node: CanvasLayer

# Shader e Materiale per Elasticità
var world_material: ShaderMaterial

# World Generation
var world_generator: WorldGenerator
var static_body: StaticBody2D

@onready var touch_controls = $MobileControls
@onready var nav_region = $NavigationRegion2D  # Trascinalo dall'editor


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

	load_music_dynamically()
	setup_shader()

	# Initialize WorldGenerator (senza StaticBody2D che viene creato in init_world)
	world_generator = WorldGenerator.new()

	generate_levels_from_settings()
	load_enemies_dynamically()
	load_level(current_level_index)


func setup_shader():
# Recupera il materiale che hai creato manualmente nell'Inspector
	world_material = self.material as ShaderMaterial
	if world_material:
		# Parametri iniziali per evitare distorsioni all'avvio
		world_material.set_shader_parameter("hit_pos", Vector2(-1000, -1000))
		world_material.set_shader_parameter("force", 0.0)
		world_material.set_shader_parameter("radius", 130.0)


func apply_elastic_impact(impact_pos: Vector2, impact_force: float):
	if not world_material:
		return

	world_material.set_shader_parameter("hit_pos", impact_pos)

	# --- MODIFICHE PER RENDERLO MENO ELASTICO ---

	# 1. Usiamo TRANS_SINE o TRANS_QUAD al posto di TRANS_ELASTIC.
	# Questo elimina il molleggio (vibrazione avanti e indietro).
	var tween = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	# 2. Riduciamo il moltiplicatore della forza (da 0.5 a 0.2 o 0.3)
	var p = clamp(impact_force * 0.2, 0.0, 50.0)

	# 3. Accorciamo la durata (da 0.6 a 0.2 o 0.3 secondi).
	# Più è basso il numero, più l'impatto sembra rigido e veloce.
	tween.tween_method(func(v): world_material.set_shader_parameter("force", v), p, 0.0, 0.25)


func generate_levels_from_settings():
	var max_levels = ProjectSettings.get_setting("global/max_levels", 3)
	levels.clear()
	var initial_enemyes_number = ProjectSettings.get_setting("global/initial_enemyes_number", 5)
	for i in range(max_levels):
		var ld = LevelData.new()
		ld.level_name = "Level " + str(i + 1)
		ld.enemy_count = initial_enemyes_number + (i * initial_enemyes_number)
		ld.noise_scale = 550.0 - (i * 40.0)
		ld.noise_threshold = 0.1 + (i * 0.01)
		ld.world_mode = LevelData.WorldShapeType.values().pick_random()
		levels.append(ld)


func load_level(index: int):
	if index >= levels.size():
		victory()
		return

	active_level = levels[index]

	update_loading_bar(0.1)
	var trans_layer = await play_transition_animation()

	play_level_music()  # <--- La musica parte qui!s

	await init_world()

# --- RIPRODUZIONE AUDIO "GO GO GO!" ---
	if index == 0 and gogogo_sound:
		var asp = AudioStreamPlayer.new()
		asp.stream = gogogo_sound
		asp.bus = &"SFX"  # Assicurati che il bus esista
		add_child(asp)
		asp.play()
		asp.finished.connect(asp.queue_free)  # Si elimina da solo quando

	if hud_node:
		var bar = hud_node.find_child("LoadingBar", true, false)
		if bar:
			bar.visible = false
		hud_node.update_level_number(index + 1)

	await play_fade_in(trans_layer)


func init_world():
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
	world_generator.initialize(map_size, nav_reg, static_body)
	world_generator.clear_world()
	world_generator.setup_noise(active_level)

	# Generate world
	match active_level.world_mode:
		LevelData.WorldShapeType.CURVES:
			world_generator.generate_curve_world(active_level)
		LevelData.WorldShapeType.SQUARE, LevelData.WorldShapeType.HEX:
			world_generator.generate_poly_world(
				active_level.world_mode, randf_range(20.0, 30.0), active_level
			)

	update_loading_bar(30)
	await get_tree().process_frame

	# Bake navigation mesh
	world_generator.bake_navigation(active_level.world_mode)
	await get_tree().process_frame

	update_loading_bar(70)
	await spawn_game_elements()
	update_loading_bar(100)

	queue_redraw()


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
	if not hud_node:
		create_ui()  # Crea l'HUD se è sparito
	else:
		# Se l'HUD esiste, forziamo il refresh dei dati
		p_node._sync_ui()

		# RICOLLEGA LA MINIMAPPA
		# Spesso la minimappa perde il riferimento al mondo quando cambi livello
		var svp_minimap = hud_node.find_child("SVPMinimap", true, false)
		if svp_minimap:
			svp_minimap.world_2d = get_world_2d()
	# 4. ORDINE DI DISEGNO (Z-INDEX)
	# Assicurati che l'astronave non finisca "sotto" la grafica del mondo
	get_viewport().canvas_cull_mask = 1 + 2
	p_node.z_index = 10

	# Forza l'aggiornamento dell'HUD con i valori attuali
	if p_node.has_method("_sync_ui"):
		p_node._sync_ui()

	var spawned = 0
	var attempts = 0
	var nav_map = get_world_2d().get_navigation_map()

	while spawned < active_level.enemy_count and attempts < active_level.enemy_count * 100:
		attempts += 1
		var max_enemy_index = clampi(current_level_index, 0, enemyes_scene.size() - 1)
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
				var e = enemyes_scene[random_index].instantiate()
				e.add_to_group("enemies")
				add_child(e)
				e.global_position = actual_nav_start
				spawned += 1

		# Attesa ogni 50 iterazioni per evitare frame drops
		if attempts % 50 == 0:
			await get_tree().process_frame

	if spawned < active_level.enemy_count:
		Log.info("Not valid map (spawn failed). Regenerating map...")
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()

		world_generator.noise.seed = randi()
		init_world.call_deferred()
		return

	if hud_node:
		hud_node.update_enemies_number(spawned)

	Log.info("Spawned OK: " + str(spawned) + ", enemies after " + str(attempts) + " attempts")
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
	for poly in world_generator.poly_polygons:
		if poly.size() > 2:
			draw_colored_polygon(poly, Color(0.13, 0.0, 0.27, 0.6))

	for outline in world_generator.poly_outlines:
		draw_polyline(outline["points"], outline["color"], outline["width"])

	# Curve world
	for p in world_generator.curve_polygons:
		if p.size() >= 3:
			var indices = Geometry2D.triangulate_polygon(p)
			if indices.size() > 0:
				draw_colored_polygon(p, wall_color)
			else:
				draw_polyline(p, wall_color, 1.0)

	for s in world_generator.curve_segments:
		draw_line(s[0], s[1], Color.CYAN, 3.0)


func play_transition_animation():
	var layer = $LoadingLayer
	var overlay = layer.get_node("ColorRect")
	var label = layer.get_node("VBoxContainer/LevelLabel")
	var bar = layer.get_node("VBoxContainer/LoadingBar")

	label.text = active_level.level_name
	label.modulate.a = 0
	bar.value = 0
	bar.visible = true

	var tween = get_tree().create_tween().set_parallel(true)
	tween.tween_property(overlay, "color:a", 1.0, 0.4)
	tween.tween_property(label, "modulate:a", 1.0, 0.6)
	await tween.finished

	return layer


func play_fade_in(layer):
	var overlay = layer.get_node("ColorRect")
	var label = layer.get_node("VBoxContainer/LevelLabel")
	var bar = layer.get_node("VBoxContainer/LoadingBar")

	var tween = get_tree().create_tween().set_parallel(true)
	tween.tween_property(overlay, "color:a", 0.0, 0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_property(bar, "modulate:a", 0.0, 0.3)
	await tween.finished

	bar.visible = false
	bar.modulate.a = 1.0


func get_noise_val(x, y):
	return world_generator.get_noise_val(x, y)


func find_safe_spawn(must_be_reachable: bool = false) -> Vector2:
	var center = Vector2(map_size / 2, map_size / 2)
	for i in range(500):
		var test_pos = Vector2(randf() * map_size, randf() * map_size)
		if get_noise_val(test_pos.x, test_pos.y) < active_level.noise_threshold - 0.1:
			if not must_be_reachable:
				return test_pos

			# Verifica se il punto può raggiungere il centro della mappa
			var path = NavigationServer2D.map_get_path(
				get_world_2d().get_navigation_map(), test_pos, center, true
			)
			if path.size() > 0:
				return test_pos
	return center


func update_loading_bar(val: float):
	var bar = $LoadingLayer/VBoxContainer/LoadingBar
	if bar:
		bar.value = val


func enemy_died():
	await get_tree().process_frame
	var enemies_number = get_tree().get_nodes_in_group("enemies").size()
	if hud_node:
		hud_node.update_enemies_number(enemies_number)

	if enemies_number == 0:
		# Aspetta 3 secondi prima di procedere
		await get_tree().create_timer(3.0).timeout
		current_level_index += 1
		#next level
		load_level(current_level_index)


func create_ui():
	hud_node = hud_scene.instantiate()
	add_child(hud_node)

# 1. Collega il mondo per la minimappa
	var svp_minimap = hud_node.find_child("SVPMinimap", true, false)
	if svp_minimap:
		svp_minimap.world_2d = get_viewport().world_2d


func update_ui(hp, shd, data_money):
	if hud_node:
		hud_node.update_health(hp)
		hud_node.update_shield(shd)
		hud_node.update_data_money(data_money)


func handle_death():
	game_over()


func game_over():
	is_game_over = true

	# Recuperiamo l'overlay
	var game_over_overlay = $CanvasLayer2/GameOverOverlay

	if game_over_overlay:
		# IMPORTANTE: Questo permette all'overlay di funzionare durante la pausa
		game_over_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		game_over_overlay.visible = true

	# Il secondo parametro 'false' dice al timer di ignorare la pausa del Tree
	await get_tree().create_timer(3.0, false).timeout

	# Ripristiniamo lo stato e cambiamo scena
	get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func victory():
	is_game_over = true
	get_tree().paused = true

	var you_win_overlay = $CanvasLayer3/YouWinOverlay

	if you_win_overlay:
		# IMPORTANTE: Questo permette all'overlay di funzionare durante la pausa
		you_win_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
		you_win_overlay.visible = true

	# Il secondo parametro 'false' dice al timer di ignorare la pausa del Tree
	await get_tree().create_timer(3.0, false).timeout

	# Ripristiniamo lo stato e cambiamo scena
	get_tree().paused = false
	get_tree().change_scene_to_file("res://scenes/ui/MainMenu.tscn")


func load_enemies_dynamically():
	enemyes_scene.clear()  # Svuota i caricamenti precedenti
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


func _physics_process(_delta):
	# Se il giocatore esiste e l'HUD è pronto, muoviamo la telecamera del radar
	if p_node and hud_node:
		var map_cam = hud_node.find_child("CameraMiniMap", true, false)
		if map_cam:
			# Forza la telecamera della minimappa a seguire il giocatore
			map_cam.global_position = p_node.global_position


func load_music_dynamically():
	var path = "res://assets/music/"
	var dir = DirAccess.open(path)

	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		var temp_music: Array = []
		while file_name != "":
			if !dir.current_is_dir():
				# Controlliamo se il file contiene le estensioni audio comuni
				# Gestiamo il fatto che in export diventano .mp3.import o .wav.import
				if (
					file_name.contains(".mp3")
					or file_name.contains(".wav")
					or file_name.contains(".ogg")
				):
					# Puliamo il nome dal suffisso .import
					var clean_path = path + file_name.replace(".import", "")

					# Evitiamo di caricare due volte lo stesso file
					if !temp_music.has(clean_path):
						Log.info("Music track found: ", clean_path)
						temp_music.append(clean_path)

			file_name = dir.get_next()

		dir.list_dir_end()

		# Carichiamo effettivamente le risorse nell'array globale
		music_tracks.clear()
		for p in temp_music:
			var res = load(p)
			if res:
				music_tracks.append(res)
	else:
		Log.error("Music not found in path: ", path)


func play_level_music():
	if music_tracks.is_empty():
		return

	if not music_player:
		music_player = AudioStreamPlayer.new()
		music_player.bus = &"Music"
		add_child(music_player)

	var track_index = randi() % music_tracks.size()
	var selected_track = music_tracks[track_index]

	# Imposta il loop (Godot 4 lo gestisce spesso nel file di import,
	# ma forzarlo via codice assicura il risultato)
	if selected_track is AudioStreamMP3:
		selected_track.loop = true
	elif selected_track is AudioStreamOggVorbis:
		selected_track.loop = true
	# Nota: per i .wav il loop si imposta solitamente nell'interfaccia di importazione

	music_player.stream = selected_track
	music_player.play()
