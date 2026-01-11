extends Node2D

const CURVE_RES = 45

var debug_paths: Array = []  # Per disegnare i percorsi di debug

# --- CONFIGURAZIONE LIVELLI ---
var current_level_index: int = 0
var levels: Array[LevelData] = []
var active_level: LevelData

var map_size: float = 0.0

# --- STATO GIOCO ---
var is_game_over: bool = false
#var player_lives: int = 3
var p_node: CharacterBody2D

# --- RIFERIMENTI ---s
#var enemy_slow_scene = preload("res://scenes/enemy/enemy_01.tscn")
var player_scene = preload("res://scenes/player/player.tscn")
var hud_scene = preload("res://scenes/ui/hud.tscn")
var gogogo_sound = preload("res://assets/sound/Go Go Go!.wav")
var music_tracks: Array[AudioStream] = []
var music_player: AudioStreamPlayer
var enemyes_scene: Array = []


var hud_node: CanvasLayer

var noise = FastNoiseLite.new()
var static_body: StaticBody2D
var offset_x: float
var offset_y: float

# Shader e Materiale per Elasticità
var world_material: ShaderMaterial

# Array per il disegno
var curve_segments: Array = []
var curve_polygons: Array = []
#var hex_polygons: Array = []
#var hex_outlines: Array = [] # Conterrà dict con {points, color, width}
# Sostituisci le vecchie variabili hex_ con queste:
var poly_polygons: Array[PackedVector2Array] = []
var poly_outlines: Array = []  # Conterrà dict con {points, color, width}

@onready var pause_overlay = $CanvasLayer/PauseOverlay
@onready var touch_controls = $MobileControls
@onready var nav_region = $NavigationRegion2D  # Trascinalo dall'editor

func _ready():
	# DisplayServer.is_touchscreen_available() restituisce true se l'emulazione è attiva
	if OS.get_name() == "Android" or DisplayServer.is_touchscreen_available():
		touch_controls.show()
		Log.info("Touch control enabled")
	else:
		touch_controls.hide()
		Log.info("Touch control disabled")

	load_music_dynamically()  # <--- Aggiungi questa
	setup_shader()
	map_size = ProjectSettings.get_setting("global/map_size", 3000.0)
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

	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 1.0 / active_level.noise_scale
	offset_x = randf() * 10000
	offset_y = randf() * 10000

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
	#active_level.world_mode = "hex" #TODO: remove
	if is_instance_valid(static_body):
		static_body.get_parent().remove_child(static_body)  # Rimuove subito dalla fisica
		static_body.queue_free()

	# Pulizia nemici esistenti (evita lo sfarfallio dei vecchi nodi)
	for enemy in get_tree().get_nodes_in_group("enemies"):
		enemy.queue_free()

# 3. PULIZIA DATA MONEY (Aggiunto qui)
	for money in get_tree().get_nodes_in_group("money"):
		money.queue_free()

	curve_segments.clear()
	curve_polygons.clear()
	#hex_polygons.clear(); hex_outlines.clear()
	poly_polygons.clear()
	poly_outlines.clear()
	debug_paths.clear()

	# Reset forzato poligono di navigazione
	nav_region.navigation_polygon = null

	static_body = StaticBody2D.new()
	static_body.add_to_group("walls")
	static_body.collision_layer = 1
	# Teniamo i muri fuori dalla NavRegion per gestire la geometria manualmente
	add_child(static_body)

	#if active_level.world_mode == "curves":
	#	generate_curve_world()
	#else:
	#	generate_hex_world()
	#
# Dentro init_world()
	match active_level.world_mode:
		LevelData.WorldShapeType.CURVES:
			generate_curve_world()
		LevelData.WorldShapeType.SQUARE, LevelData.WorldShapeType.HEX:
			generate_poly_world(active_level.world_mode, randf_range(20.0, 30.0))

	update_loading_bar(30)
	nav_region.navigation_polygon = null
	await get_tree().process_frame

	# --- NUOVO SISTEMA DI NAVIGAZIONE ROBUSTO ---
	var new_nav_poly = NavigationPolygon.new()
	new_nav_poly.cell_size = 16.0
	new_nav_poly.agent_radius = 80.0

	# 1. Definiamo i confini del mondo
	var bounding_outline = PackedVector2Array(
		[Vector2(0, 0), Vector2(map_size, 0), Vector2(map_size, map_size), Vector2(0, map_size)]
	)
	new_nav_poly.add_outline(bounding_outline)

	# 2. Prepariamo i dati sorgente per il Baking
	var source_geometry = NavigationMeshSourceGeometryData2D.new()

	# Aggiungiamo i poligoni dei muri alla geometria sorgente.
	# Il server si occuperà di pulire le sovrapposizioni durante il bake.
	#var source_polys = curve_polygons if active_level.world_mode == "curves" else hex_polygons
# Selezioniamo l'array corretto in base al WorldMode definito in LevelData
	var source_polys: Array
	if active_level.world_mode == LevelData.WorldShapeType.CURVES:
		source_polys = curve_polygons
	else:
		# Questo copre sia POLYGON che potenzialmente CIRCLE (se salvato qui)
		source_polys = poly_polygons

	for poly in source_polys:
		if poly.size() >= 3:
			#source_geometry.add_traversable_outline(poly) # Aggiunge come ostacoli
			source_geometry.add_obstruction_outline(poly)

	# 3. Baking moderno (senza usare make_polygons_from_outlines)
	NavigationServer2D.bake_from_source_geometry_data(new_nav_poly, source_geometry)

	# 4. Applichiamo e sincronizziamo
	nav_region.navigation_polygon = new_nav_poly
	NavigationServer2D.map_force_update(get_world_2d().get_navigation_map())
	await get_tree().process_frame

	update_loading_bar(70)
	await spawn_game_elements()
	update_loading_bar(100)

	queue_redraw()


func spawn_game_elements():
	# 1. POSIZIONAMENTO
	Log.info("Spawning elements")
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

	debug_paths.clear()
	var spawned = 0
	var attempts = 0
	var nav_map = get_world_2d().get_navigation_map()

	#await NavigationServer2D.map_changed # Attendi che il server confermi il cambio mappa
	while spawned < active_level.enemy_count and attempts < active_level.enemy_count * 100:
		attempts += 1
		var max_enemy_index = clampi(current_level_index, 0, enemyes_scene.size() - 1)
		var test_pos = Vector2(randf() * map_size, randf() * map_size)

		if get_noise_val(test_pos.x, test_pos.y) >= active_level.noise_threshold - 0.1:
			continue

		var path = NavigationServer2D.map_get_path(nav_map, test_pos, p_node.global_position, true)

		if path.size() >= 2:
			# CONTROLLO REALE RAGGIUNGIBILITÀ
			var last_point = path[path.size() - 1]
			var actual_nav_start = path[0]
			if last_point.distance_to(p_node.global_position) < 50.0:  # Soglia tolleranza
				if test_pos.distance_to(p_node.global_position) < map_size * 0.15:
					continue

				debug_paths.append(path)
				#var e = enemyes_scene[0].instantiate() # Usa la tua logica random
				var random_index = int(pow(randf(), 0.5) * (max_enemy_index + 1))
				random_index = clampi(random_index, 0, max_enemy_index)
				var e = enemyes_scene[random_index].instantiate()
				e.add_to_group("enemies")
				#e.position = test_pos
				#
				add_child(e)
				#e.global_position = test_pos
				e.global_position = actual_nav_start
				# RESET FISICA: forziamo la velocità a zero per sicurezza

				spawned += 1

		if attempts % 20 == 0:
			await get_tree().process_frame

		# --- CONTROLLO FALLIMENTO SPAWN ---
	if spawned < active_level.enemy_count:
		Log.info("Not valid map (spawn failed). Regenerating map...")
		# Rimuoviamo eventuali nemici parzialmente spawnati per pulizia
		for enemy in get_tree().get_nodes_in_group("enemies"):
			enemy.queue_free()

		noise.seed = randi()  # Cambia il seed per non ripetere l'errore
		init_world.call_deferred()  # Ricomincia il processo
		return
	
	if hud_node:
		var enemies_number = get_tree().get_nodes_in_group("enemies").size()
		hud_node.update_enemies_number(enemies_number)		

	queue_redraw()

func generate_poly_world(shape_type: LevelData.WorldShapeType, size: float):
	poly_polygons.clear()
	poly_outlines.clear()
	var created_points = {}

	for child in static_body.get_children():
		child.queue_free()

	var spacing_x: float
	var spacing_y: float
	var rotation_offset: float = 0.0
	var use_offset: bool = false
	var sides: int = 4

	# Setup parametri specifici
	match shape_type:
		LevelData.WorldShapeType.SQUARE:
			var side_len = size * sqrt(2)
			spacing_x = side_len
			spacing_y = side_len
			rotation_offset = 45.0
			sides = 4
		LevelData.WorldShapeType.HEX:
			spacing_x = size * sqrt(3)
			spacing_y = size * 1.5
			rotation_offset = -90.0
			use_offset = true
			sides = 6
		_:
			return

	var cols = int(map_size / spacing_x) + 1
	var rows = int(map_size / spacing_y) + 1

	for r in range(rows):
		for c in range(cols):
			var cx = c * spacing_x + ((r % 2) * (spacing_x / 2.0) if use_offset else 0.0)
			var cy = r * spacing_y

			if get_noise_val(cx, cy) > active_level.noise_threshold:
				var points = PackedVector2Array()
				for i in range(sides):
					var a = deg_to_rad(i * (360.0 / sides) + rotation_offset)
					points.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * size)

				_process_poly_data(points, cx, cy, spacing_x, created_points)


# Funzione interna per gestire disegno e collisioni
func _process_poly_data(
	points: PackedVector2Array, cx: float, cy: float, sp: float, created_points: Dictionary
):
	poly_polygons.append(points)

	var is_boundary = false
	for n in [Vector2(sp, 0), Vector2(-sp, 0), Vector2(0, sp), Vector2(0, -sp)]:
		if get_noise_val(cx + n.x, cy + n.y) <= active_level.noise_threshold:
			is_boundary = true
			break

	var outline = PackedVector2Array(points)
	outline.append(points[0])

	var color = Color(1, 0, 1, 0.8) if is_boundary else Color(1, 0, 1, 0.15)
	poly_outlines.append({"points": outline, "color": color, "width": 2.5 if is_boundary else 1.0})

	if is_boundary:
		for p in points:
			var key = str(round(p.x)) + "," + str(round(p.y))
			if not created_points.has(key):
				var col = CollisionShape2D.new()
				col.shape = CircleShape2D.new()
				col.shape.radius = 8.0
				col.position = p
				static_body.add_child(col)
				created_points[key] = true


func _draw():
	# Sfondo muri esterni
	#var margin: float = max(map_size * 0.5, 2000.0)
	#var wall_color = Color(0.02, 0.02, 0.1)
	#	# Rettangolo Superiore (copre tutta la larghezza inclusi i margini laterali)
	#draw_rect(Rect2(-margin, -margin, map_size + (margin * 2), margin), wall_color)
	#
	## Rettangolo Inferiore
	#draw_rect(Rect2(-margin, map_size, map_size + (margin * 2), margin), wall_color)
	#
	## Rettangolo Sinistro (altezza pari alla sola mappa)
	#draw_rect(Rect2(-margin, 0, margin, map_size), wall_color)
	#
	## Rettangolo Destro
	#draw_rect(Rect2(map_size, 0, margin, map_size), wall_color)

# 1  SFONDO MURI ESTERNI
# --- Modifiche nel _ready() ---

# Configurazione colori
	var wall_color = Color(0.04, 0.04, 0.15)
	var black = Color.BLACK

	# Parametri di risoluzione
	var view_size = get_viewport_rect().size
	var screen_max = max(view_size.x, view_size.y)

	# La sfumatura si completa in questa distanza (pixel)
	var g_dist: float = 800.0
	# Il margine totale per coprire lo schermo oltre la sfumatura
	var margin: float = screen_max * 2.0

	# --- 1. RETTANGOLI LATERALI (Senza sovrapposizioni) ---

	# Superiore
	draw_primitive(
		PackedVector2Array(
			[Vector2(0, -g_dist), Vector2(map_size, -g_dist), Vector2(map_size, 0), Vector2(0, 0)]
		),
		PackedColorArray([black, black, wall_color, wall_color]),
		PackedVector2Array()
	)
	draw_rect(Rect2(0, -margin, map_size, margin - g_dist), black)  # Riempimento nero extra

	# Inferiore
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
	draw_rect(Rect2(0, map_size + g_dist, map_size, margin), black)  # Riempimento nero extra

	# Sinistro
	draw_primitive(
		PackedVector2Array(
			[Vector2(-g_dist, 0), Vector2(0, 0), Vector2(0, map_size), Vector2(-g_dist, map_size)]
		),
		PackedColorArray([black, wall_color, wall_color, black]),
		PackedVector2Array()
	)
	draw_rect(Rect2(-margin, 0, margin - g_dist, map_size), black)  # Riempimento nero extra

	# Destro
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
	draw_rect(Rect2(map_size + g_dist, 0, margin, map_size), black)  # Riempimento nero extra

	# --- 2. ANGOLI (Sfumatura verso il nero) ---

	# Alto-Sinistra
	draw_primitive(
		PackedVector2Array(
			[Vector2(-g_dist, -g_dist), Vector2(0, -g_dist), Vector2(0, 0), Vector2(-g_dist, 0)]
		),
		PackedColorArray([black, black, wall_color, black]),
		PackedVector2Array()
	)
	# Alto-Destra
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
	# Basso-Sinistra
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
	# Basso-Destra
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

	# Riempimento nero per gli angoli remoti
	draw_rect(Rect2(-margin, -margin, margin, margin - g_dist), black)  # Angolo remoto alto-sx
	draw_rect(Rect2(map_size + g_dist, -margin, margin, margin), black)  # Angolo remoto alto-dx
	draw_rect(Rect2(-margin, map_size + g_dist, margin, margin), black)  # Angolo remoto basso-sx
	draw_rect(Rect2(map_size, map_size + g_dist, margin, margin), black)  # Angolo remoto basso-dx
	# Poligoni Hex (Riempimento)
	#for poly in hex_polygons:
	for poly in poly_polygons:
		#draw_colored_polygon(poly, Color(0.13, 0.0, 0.27, 0.6))
		if poly.size() > 2:
			# Il colore ha un alpha basso per gestire eventuali sovrapposizioni
			draw_colored_polygon(poly, Color(0.13, 0.0, 0.27, 0.6))

	# Outlines Hex (Bordi differenziati)
	#for outline in hex_outlines:
	for outline in poly_outlines:
		# Aggiungiamo l'ultimo punto per chiudere l'esagono nel disegno
		var p = outline["points"]
		var closed_points = PackedVector2Array(p)
		closed_points.append(p[0])
		#draw_polyline(closed_points, outline["color"], outline["width"])
		draw_polyline(outline["points"], outline["color"], outline["width"])
	# Usiamo direttamente i punti salvati perché sono già chiusi

	# Curve Mode
	for p in curve_polygons:
		#draw_colored_polygon(p, Color(0.04, 0.04, 0.15))
		if p.size() >= 3:
			var indices = Geometry2D.triangulate_polygon(p)
			if indices.size() > 0:
				draw_colored_polygon(p, wall_color)
			else:
				# Se la triangolazione fallisce, disegniamo solo il contorno per non crashare
				draw_polyline(p, wall_color, 1.0)

	for s in curve_segments:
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
	tween.tween_property(overlay, "color:a", 1.0, 0.4)  # Sfondo nero
	tween.tween_property(label, "modulate:a", 1.0, 0.6)  # Appare il testo
	await tween.finished

	# Resta in nero mentre carichiamo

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
	bar.modulate.a = 1.0  # Resetta per il prossimo livello


func get_noise_val(x, y):
	var val = noise.get_noise_2d(x + offset_x, y + offset_y)

	# Aumentiamo la zona di sicurezza centrale per prevenire sacche chiuse
	#var safe_zone = 80.0
	#var mid = map_size / 2.0
	#var dist_to_mid = Vector2(x, y).distance_to(Vector2(mid, mid))
	#
	## Se siamo vicini al centro, forziamo il vuoto in modo più aggressivo
	#if dist_to_mid < safe_zone:
	#	return -0.5
	#
	## Mantieni il resto del tuo codice (tunnel e bordi)
	#var tunnel_size = 60.0
	#if abs(x - mid) < tunnel_size or abs(y - mid) < tunnel_size:
	#	val = lerp(val, -0.5, 1.0 - (min(abs(x-mid), abs(y-mid)) / tunnel_size))

	#genera muro perimetrale per non lasciare buchi nella mappa
	var edge = min(min(x, map_size - x), min(y, map_size - y)) / 150.0
	if edge < 1.0:
		val += (1.0 - edge) * 1.5

	return val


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


func generate_curve_world():
	for x in range(0, map_size, CURVE_RES):
		for y in range(0, map_size, CURVE_RES):
			var v0 = get_noise_val(x, y)
			var v1 = get_noise_val(x + CURVE_RES, y)
			var v2 = get_noise_val(x + CURVE_RES, y + CURVE_RES)
			var v3 = get_noise_val(x, y + CURVE_RES)
			var code = 0
			if v0 > active_level.noise_threshold:
				code |= 8
			if v1 > active_level.noise_threshold:
				code |= 4
			if v2 > active_level.noise_threshold:
				code |= 2
			if v3 > active_level.noise_threshold:
				code |= 1
			if code > 0:
				_process_marching_square_lerp(code, x, y, v0, v1, v2, v3)


func _process_marching_square_lerp(code, x, y, v0, v1, v2, v3):
	var p0 = Vector2(x, y)
	var p1 = Vector2(x + CURVE_RES, y)
	var p2 = Vector2(x + CURVE_RES, y + CURVE_RES)
	var p3 = Vector2(x, y + CURVE_RES)
	var get_l = func(pa, pb, va, vb):
		return pa + ((active_level.noise_threshold - va) / (vb - va)) * (pb - pa)
	var top = get_l.call(p0, p1, v0, v1)
	var right = get_l.call(p1, p2, v1, v2)
	var bottom = get_l.call(p3, p2, v3, v2)
	var left = get_l.call(p0, p3, v0, v3)

	var poly = []
	var segs = []

	match code:
		15:
			poly = [p0, p1, p2, p3]
		1:
			poly = [left, bottom, p3]
			segs = [[left, bottom]]
		2:
			poly = [bottom, right, p2]
			segs = [[bottom, right]]
		3:
			poly = [left, right, p2, p3]
			segs = [[left, right]]
		4:
			poly = [top, right, p1]
			segs = [[top, right]]
		5:
			curve_polygons.append(PackedVector2Array([top, p1, right, bottom, p3, left]))
			segs = [[top, left], [right, bottom]]
		6:
			poly = [top, bottom, p2, p1]
			segs = [[top, bottom]]
		7:
			poly = [top, left, p3, p2, p1]
			segs = [[top, left]]
		8:
			poly = [top, left, p0]
			segs = [[top, left]]
		9:
			poly = [top, bottom, p3, p0]
			segs = [[top, bottom]]
		10:
			curve_polygons.append(PackedVector2Array([top, right, p2, bottom, left, p0]))
			segs = [[top, right], [left, bottom]]
		11:
			poly = [top, right, p2, p3, p0]
			segs = [[top, right]]
		12:
			poly = [left, right, p1, p0]
			segs = [[left, right]]
		13:
			poly = [right, bottom, p3, p0, p1]
			segs = [[right, bottom]]
		14:
			poly = [left, bottom, p2, p1, p0]
			segs = [[left, bottom]]

	if poly.size() >= 3:
		var packed_poly = PackedVector2Array(poly)
		curve_polygons.append(packed_poly)

		# Controllo critico: static_body deve esistere
		if is_instance_valid(static_body):
			var col_poly = CollisionPolygon2D.new()
			col_poly.polygon = packed_poly
			static_body.add_child(col_poly)

	for s in segs:
		curve_segments.append(s)


func _add_physics_chain(a, b):
	var steps = ceil(a.distance_to(b) / 10.0)
	for i in range(steps + 1):
		var col = CollisionShape2D.new()
		col.shape = CircleShape2D.new()
		col.shape.radius = 4.0
		col.position = a.lerp(b, float(i) / steps)
		static_body.add_child(col)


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
