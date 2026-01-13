extends Node

class_name WorldGenerator

var noise = FastNoiseLite.new()
var offset_x: float = 0.0
var offset_y: float = 0.0
var map_size: float = 3000.0

var curve_segments: Array = []
var curve_polygons: Array = []
var poly_polygons: Array[PackedVector2Array] = []
var poly_outlines: Array = []
var poly_polygon_colors: Array = []  # Colori per i poligoni (opzionale)

var noise_cache: Dictionary = {}
var noise_cache_size: int = 0
const MAX_NOISE_CACHE: int = 5000
const CURVE_RES: int = 45

var static_body: StaticBody2D
var nav_region: NavigationRegion2D

signal generation_complete


func initialize(p_map_size: float, p_nav_region: NavigationRegion2D, p_static_body: StaticBody2D):
	map_size = p_map_size
	nav_region = p_nav_region
	static_body = p_static_body


func setup_noise(active_level):
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 1.0 / active_level.noise_scale
	offset_x = randf() * 10000
	offset_y = randf() * 10000


func clear_world():
	curve_segments.clear()
	curve_polygons.clear()
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()
	noise_cache.clear()
	noise_cache_size = 0

	if is_instance_valid(static_body):
		for child in static_body.get_children():
			child.queue_free()

	nav_region.navigation_polygon = null


func get_noise_val(x: float, y: float) -> float:
	var cache_key = Vector2i(int(x) >> 4, int(y) >> 4)
	if cache_key in noise_cache:
		return noise_cache[cache_key]

	var val = noise.get_noise_2d(x + offset_x, y + offset_y)

	var edge = min(min(x, map_size - x), min(y, map_size - y)) / 150.0
	if edge < 1.0:
		val += (1.0 - edge) * 1.5

	if noise_cache_size < MAX_NOISE_CACHE:
		noise_cache[cache_key] = val
		noise_cache_size += 1

	return val


func generate_poly_world(shape_type, size: float, active_level):
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()

	var created_points = {}  # Mantieni questo tra tutti i poligoni
	
	# Sistema di colori da ProjectSettings
	var neon_colors = ProjectSettings.get_setting("color_scheme/neon_colors", PackedColorArray())
	if neon_colors.is_empty():
		# Fallback se non trovato
		neon_colors = PackedColorArray([
			Color(1, 0, 0, 1),      # Rosso
			Color(1, 0.6, 0, 1),    # Arancio
			Color(0, 1, 0, 1),      # Verde
			Color(0, 1, 1, 1),      # Ciano
			Color(0, 0.4, 1, 1),    # Blu
			Color(1, 0, 1, 1),      # Magenta
		])
	
	# Tutti i mondi usano colori neon casuali dalla palette
	var uniform_color: Color = neon_colors[randi() % neon_colors.size()]

	var spacing_x: float
	var spacing_y: float
	var rotation_offset: float = 0.0
	var use_offset: bool = false
	var sides: int = 4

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
		LevelData.WorldShapeType.DIAMONDS:
			var side_len = size * sqrt(2)
			spacing_x = side_len
			spacing_y = side_len
			rotation_offset = 0.0
			sides = 4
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

				_process_poly_data(points, cx, cy, spacing_x, created_points, active_level, uniform_color, shape_type)


func generate_curve_world(active_level):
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
				_process_marching_square_lerp(code, x, y, v0, v1, v2, v3, active_level)


func _process_poly_data(
	points: PackedVector2Array,
	cx: float,
	cy: float,
	sp: float,
	created_points: Dictionary,
	active_level,
	uniform_color: Color,
	shape_type: int = 0
):
	poly_polygons.append(points)
	
	# Aggiungi il colore con trasparenza diversa in base al tipo di mondo
	var poly_fill_color = uniform_color
	if shape_type == LevelData.WorldShapeType.SQUARE:
		# SQUARE: leggi alpha da ProjectSettings
		var alpha = ProjectSettings.get_setting("color_scheme/square_interior_alpha", 0.85)
		poly_fill_color.a = alpha
	else:
		# HEX e DIAMONDS: leggi alpha da ProjectSettings
		var alpha = ProjectSettings.get_setting("color_scheme/hex_diamonds_interior_alpha", 0.25)
		poly_fill_color.a = alpha
	poly_polygon_colors.append(poly_fill_color)

	var is_boundary = false
	for n in [Vector2(sp, 0), Vector2(-sp, 0), Vector2(0, sp), Vector2(0, -sp)]:
		if get_noise_val(cx + n.x, cy + n.y) <= active_level.noise_threshold:
			is_boundary = true
			break

	var outline = PackedVector2Array(points)
	outline.append(points[0])

	# Colore del bordo: per SQUARE leggi da ProjectSettings, per altri usa il colore base
	var outline_color = uniform_color
	if shape_type == LevelData.WorldShapeType.SQUARE:
		# SQUARE: bordo da ProjectSettings
		outline_color = ProjectSettings.get_setting("color_scheme/square_outline_color", Color(1, 1, 1, 1))
	else:
		# HEX e DIAMONDS: bordo del colore base ma con alpha da ProjectSettings
		var alpha = ProjectSettings.get_setting("color_scheme/hex_diamonds_outline_alpha", 0.9)
		outline_color.a = alpha
	poly_outlines.append({"points": outline, "color": outline_color, "width": 2.5 if is_boundary else 1.0})

	if is_boundary:
		for p in points:
			var key = str(int(p.x)) + "," + str(int(p.y))
			if not created_points.has(key):
				var col = CollisionShape2D.new()
				col.shape = CircleShape2D.new()
				col.shape.radius = 8.0
				col.position = p
				static_body.add_child(col)
				created_points[key] = true


func _process_marching_square_lerp(
	code: int, x: float, y: float, v0: float, v1: float, v2: float, v3: float, active_level
):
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

		if is_instance_valid(static_body):
			var col_poly = CollisionPolygon2D.new()
			col_poly.polygon = packed_poly
			static_body.add_child(col_poly)

	for s in segs:
		curve_segments.append(s)


func bake_navigation(world_mode: LevelData.WorldShapeType):
	var new_nav_poly = NavigationPolygon.new()
	new_nav_poly.cell_size = 16.0
	new_nav_poly.agent_radius = 80.0

	var bounding_outline = PackedVector2Array(
		[Vector2(0, 0), Vector2(map_size, 0), Vector2(map_size, map_size), Vector2(0, map_size)]
	)
	new_nav_poly.add_outline(bounding_outline)

	var source_geometry = NavigationMeshSourceGeometryData2D.new()

	var source_polys: Array
	if world_mode == LevelData.WorldShapeType.CURVES:
		source_polys = curve_polygons
	elif world_mode == LevelData.WorldShapeType.VORONOI:
		# Per VORONOI, i poligoni sono ostacoli (da evitare)
		# Usa gli stessi como obstruction, non traversable
		source_polys = poly_polygons
	else:
		source_polys = poly_polygons

	for poly in source_polys:
		if poly.size() >= 3:
			source_geometry.add_obstruction_outline(poly)

	NavigationServer2D.bake_from_source_geometry_data(new_nav_poly, source_geometry)

	nav_region.navigation_polygon = new_nav_poly
	NavigationServer2D.map_force_update(nav_region.get_world_2d().get_navigation_map())

	generation_complete.emit()


func generate_voronoi_world(active_level):
	# Usa Worley Noise per generare pattern Voronoi
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()
	
	var cell_size = 80.0  # Dimensione delle celle per i seed
	var grid_cols = int(map_size / cell_size) + 2
	var grid_rows = int(map_size / cell_size) + 2
	
	# Genera seed points casuali nella griglia
	var seed_points = []
	for gy in range(grid_rows):
		for gx in range(grid_cols):
			var grid_x = gx * cell_size
			var grid_y = gy * cell_size
			# Aggiungi randomità entro ogni cella della griglia
			var seed_x = grid_x + randf_range(0, cell_size)
			var seed_y = grid_y + randf_range(0, cell_size)
			seed_points.append(Vector2(seed_x, seed_y))
	
	# Per ogni cella della mappa, determina il seed più vicino (Worley)
	var cell_res = 20.0  # Risoluzione della griglia di calcolo
	var voronoi_cells = {}  # Mappa seed_index -> array di pixel
	
	for y in range(0, int(map_size), int(cell_res)):
		for x in range(0, int(map_size), int(cell_res)):
			if get_noise_val(float(x), float(y)) > active_level.noise_threshold:
				# Trova il seed più vicino
				var closest_seed_idx = 0
				var min_dist = INF
				for i in range(seed_points.size()):
					var dist = seed_points[i].distance_to(Vector2(x, y))
					if dist < min_dist:
						min_dist = dist
						closest_seed_idx = i
				
				if closest_seed_idx not in voronoi_cells:
					voronoi_cells[closest_seed_idx] = []
				voronoi_cells[closest_seed_idx].append(Vector2(x, y))
	
	# Genera poligoni dalle celle Voronoi raggruppate
	var created_polys = {}
	
	# Decidi UNA VOLTA se questo mondo usa colori variati (10%) o uniforme (90%)
	var world_use_varied_colors = randf() < 0.1
	var neon_colors = ProjectSettings.get_setting("color_scheme/neon_colors", PackedColorArray())
	if neon_colors.is_empty():
		# Fallback se non trovato
		neon_colors = PackedColorArray([
			Color(1, 0, 0, 1),      # Rosso
			Color(1, 0.6, 0, 1),    # Arancio
			Color(0, 1, 0, 1),      # Verde
			Color(0, 1, 1, 1),      # Ciano
			Color(0, 0.4, 1, 1),    # Blu
			Color(1, 0, 1, 1),      # Magenta
		])
	
	# Se uniforme (90%), scegli UN colore casuale per tutto il mondo
	# Se variato (10%), ogni poligono avrà colore diverso
	var uniform_color: Color
	if not world_use_varied_colors:
		# Scegli un colore casuale dalla palette per l'intero mondo
		uniform_color = neon_colors[randi() % neon_colors.size()]
	else:
		uniform_color = neon_colors[5]  # Magenta come default
	
	for seed_idx in voronoi_cells.keys():
		var pixels = voronoi_cells[seed_idx]
		if pixels.size() < 4:
			continue
		
		# Calcola il convex hull dei pixel
		var hull = _compute_convex_hull(pixels)
		if hull.size() < 3:
			continue
		
		var hull_key = str(seed_idx)
		if hull_key in created_polys:
			continue
		created_polys[hull_key] = true
		
		# Colore del poligono: varia in base al seed se il mondo ha colori variati
		var base_color: Color
		if world_use_varied_colors:
			var color_idx = seed_idx % 6
			base_color = neon_colors[color_idx]
		else:
			base_color = uniform_color
		
		# Interno: stesso colore ma più trasparente
		var poly_fill_color = base_color
		poly_fill_color.a = 0.25  # Interno semi-trasparente
		
		poly_polygons.append(hull)
		poly_polygon_colors.append(poly_fill_color)
		
		# Determina se è boundary
		var is_boundary = false
		var center = Vector2.ZERO
		for p in hull:
			center += p
		center /= hull.size()
		
		for n in [Vector2(cell_res, 0), Vector2(-cell_res, 0), Vector2(0, cell_res), Vector2(0, -cell_res)]:
			if get_noise_val(center.x + n.x, center.y + n.y) <= active_level.noise_threshold:
				is_boundary = true
				break
		
		# Crea l'outline
		var outline = PackedVector2Array(hull)
		outline.append(hull[0])
		
		# Bordo: stesso colore ma più luminoso e opaco
		var outline_color = base_color
		outline_color.a = 0.9  # Bordo luminoso e opaco
		poly_outlines.append({"points": outline, "color": outline_color, "width": 2.5 if is_boundary else 1.0})
		
		# Crea collision polygon per l'intero poligono
		if is_instance_valid(static_body):
			var col_poly = CollisionPolygon2D.new()
			col_poly.polygon = hull
			static_body.add_child(col_poly)


func _compute_convex_hull(points: Array) -> PackedVector2Array:
	# Graham scan per il convex hull
	if points.size() < 3:
		return PackedVector2Array(points)
	
	# Trova il punto più in basso a sinistra
	var start = points[0]
	for p in points:
		if p.y > start.y or (p.y == start.y and p.x < start.x):
			start = p
	
	# Ordina i punti per angolo rispetto a start
	var sorted_points = points.duplicate()
	sorted_points.sort_custom(func(a, b):
		if a == start:
			return true
		if b == start:
			return false
		var angle_a = atan2(a.y - start.y, a.x - start.x)
		var angle_b = atan2(b.y - start.y, b.x - start.x)
		return angle_a < angle_b
	)
	
	# Costruisci il hull
	var hull = []
	for p in sorted_points:
		# Rimuovi i punti che fanno turn a destra
		while hull.size() >= 2:
			var o = hull[-2]
			var a = hull[-1]
			var cross = (a.x - o.x) * (p.y - o.y) - (a.y - o.y) * (p.x - o.x)
			if cross <= 0:
				hull.pop_back()
			else:
				break
		hull.append(p)
	
	return PackedVector2Array(hull)
