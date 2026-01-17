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
var world_uniform_color: Color = Color.WHITE  # Colore uniforme del mondo

var noise_cache: Dictionary = {}
var noise_cache_size: int = 0
const MAX_NOISE_CACHE: int = 5000
const CURVE_RES: int = 50

var static_body: StaticBody2D
var nav_region: NavigationRegion2D

signal generation_complete

# Costante per il fallback dei colori neon
const DEFAULT_NEON_COLORS = [
	Color(1, 0, 0, 1),  # Rosso
	Color(1, 0.6, 0, 1),  # Arancio
	Color(0, 1, 0, 1),  # Verde
	Color(0, 1, 1, 1),  # Ciano
	Color(0, 0.4, 1, 1),  # Blu
	Color(1, 0, 1, 1),  # Magenta
]

# Cache per le shape config
var shape_configs = {}


func _ready():
	# Precalcola le configurazioni delle shape per evitare match ripetuti
	shape_configs = {
		LevelData.WorldShapeType.SQUARE:
		{"side_len_mult": sqrt(2), "rotation": 45.0, "sides": 4, "offset": false},
		LevelData.WorldShapeType.HEX:
		{"spacing_x": 0, "spacing_y": 0, "rotation": -90.0, "sides": 6, "offset": true},
		LevelData.WorldShapeType.DIAMONDS:
		{"side_len_mult": sqrt(2), "rotation": 0.0, "sides": 4, "offset": false}
	}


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


func _get_neon_colors() -> PackedColorArray:
	"""Ottiene i colori neon da ProjectSettings con fallback"""
	var colors = ProjectSettings.get_setting("color_scheme/neon_colors", PackedColorArray())
	if colors.is_empty():
		colors = PackedColorArray(DEFAULT_NEON_COLORS)
	return colors


func _get_shape_params(shape_type: int, size: float) -> Dictionary:
	"""Calcola i parametri di spacing e rotazione per una shape"""
	var params = {
		"spacing_x": 0.0, "spacing_y": 0.0, "rotation_offset": 0.0, "use_offset": false, "sides": 4
	}

	if shape_type == LevelData.WorldShapeType.SQUARE:
		var side_len = size * sqrt(2)
		params["spacing_x"] = side_len
		params["spacing_y"] = side_len
		params["rotation_offset"] = 45.0
	elif shape_type == LevelData.WorldShapeType.HEX:
		params["spacing_x"] = size * sqrt(3)
		params["spacing_y"] = size * 1.5
		params["rotation_offset"] = -90.0
		params["use_offset"] = true
		params["sides"] = 6
	elif shape_type == LevelData.WorldShapeType.DIAMONDS:
		var side_len = size * sqrt(2)
		params["spacing_x"] = side_len
		params["spacing_y"] = side_len
		params["rotation_offset"] = 0.0

	return params


func _get_poly_colors(shape_type: int, uniform_color: Color) -> Dictionary:
	"""Calcola i colori fill e outline per un poligono basato sul tipo di shape"""
	var result = {"fill": uniform_color, "outline": uniform_color}

	if shape_type == LevelData.WorldShapeType.SQUARE:
		var alpha = ProjectSettings.get_setting("color_scheme/square_interior_alpha", 0.85)
		result["fill"].a = alpha
		result["outline"] = ProjectSettings.get_setting(
			"color_scheme/square_outline_color", Color(1, 1, 1, 1)
		)
	else:
		var alpha = ProjectSettings.get_setting("color_scheme/hex_diamonds_interior_alpha", 0.25)
		result["fill"].a = alpha
		var outline_alpha = ProjectSettings.get_setting(
			"color_scheme/hex_diamonds_outline_alpha", 0.9
		)
		result["outline"].a = outline_alpha

	return result


func generate_poly_world(shape_type, size: float, active_level):
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()

	var created_points = {}
	var neon_colors = _get_neon_colors()
	var uniform_color: Color = neon_colors[randi() % neon_colors.size()]
	world_uniform_color = uniform_color  # Salva il colore uniforme
	var params = _get_shape_params(shape_type, size)

	var cols = int(map_size / params["spacing_x"]) + 1
	var rows = int(map_size / params["spacing_y"]) + 1

	for r in range(rows):
		for c in range(cols):
			var cx = (
				c * params["spacing_x"]
				+ ((r % 2) * (params["spacing_x"] / 2.0) if params["use_offset"] else 0.0)
			)
			var cy = r * params["spacing_y"]

			if get_noise_val(cx, cy) > active_level.noise_threshold:
				var points = PackedVector2Array()
				for i in range(params["sides"]):
					var a = deg_to_rad(i * (360.0 / params["sides"]) + params["rotation_offset"])
					points.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * size)

				_process_poly_data(
					points,
					cx,
					cy,
					params["spacing_x"],
					created_points,
					active_level,
					uniform_color,
					shape_type
				)


func generate_curve_world(active_level):
	# Usa il colore passato da game_scene (world_fill_color.darkened(0.8))
	# Se non è disponibile, usa white
	var neon_colors = _get_neon_colors()
	world_uniform_color = neon_colors[randi() % neon_colors.size()].darkened(0.8)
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

	var colors = _get_poly_colors(shape_type, uniform_color)
	poly_polygon_colors.append(colors["fill"])

	var is_boundary = false
	for n in [Vector2(sp, 0), Vector2(-sp, 0), Vector2(0, sp), Vector2(0, -sp)]:
		if get_noise_val(cx + n.x, cy + n.y) <= active_level.noise_threshold:
			is_boundary = true
			break

	var outline = PackedVector2Array(points)
	outline.append(points[0])
	poly_outlines.append(
		{
			"points": outline,
			"color": colors["outline"],
			"width": 2.5 if is_boundary else 1.0,
			"is_boundary": is_boundary
		}
	)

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
	new_nav_poly.cell_size = 30.0     #più è piccola migliore è il pathfinding/verifica dei boundaries, ma minori performances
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
	elif world_mode == LevelData.WorldShapeType.BUBBLE:
		# Le bolle sono ostacoli (come VORONOI)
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
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()

	var cell_size = 80.0
	var cell_res = 20.0
	var neon_colors = _get_neon_colors()
	var world_use_varied_colors = randf() < 0.1
	var uniform_color = (
		neon_colors[randi() % neon_colors.size()] if not world_use_varied_colors else neon_colors[5]
	)
	world_uniform_color = uniform_color  # Salva il colore uniforme

	# Genera seed points casuali nella griglia
	var seed_points = PackedVector2Array()
	var grid_cols = int(map_size / cell_size) + 2
	var grid_rows = int(map_size / cell_size) + 2

	for gy in range(grid_rows):
		for gx in range(grid_cols):
			var grid_x = gx * cell_size
			var grid_y = gy * cell_size
			seed_points.append(
				Vector2(grid_x + randf_range(0, cell_size), grid_y + randf_range(0, cell_size))
			)

	# Classifica i pixel in celle Voronoi
	var voronoi_cells = {}
	for y in range(0, int(map_size), int(cell_res)):
		for x in range(0, int(map_size), int(cell_res)):
			if get_noise_val(float(x), float(y)) > active_level.noise_threshold:
				var pos = Vector2(x, y)
				var closest_idx = _find_closest_seed(pos, seed_points)
				if closest_idx not in voronoi_cells:
					voronoi_cells[closest_idx] = []
				voronoi_cells[closest_idx].append(pos)

	# Genera poligoni dalle celle Voronoi
	var created_polys = {}
	for seed_idx in voronoi_cells.keys():
		var pixels = voronoi_cells[seed_idx]
		if pixels.size() < 4:
			continue

		var hull = _compute_convex_hull(pixels)
		if hull.size() < 3 or (str(seed_idx) in created_polys):
			continue

		created_polys[str(seed_idx)] = true
		var base_color = neon_colors[seed_idx % 6] if world_use_varied_colors else uniform_color

		_add_voronoi_polygon(hull, base_color, cell_res, active_level)


func generate_bubble_world(active_level):
	"""Mondo con bolle (Voronoi con confini circolari morbidi)"""
	poly_polygons.clear()
	poly_outlines.clear()
	poly_polygon_colors.clear()

	var cell_size = 50.0
	var cell_res = 18.0
	var neon_colors = _get_neon_colors()
	# Un colore uniforme puro per tutte le bolle
	var uniform_color = neon_colors[randi() % neon_colors.size()]
	world_uniform_color = uniform_color

	# Genera seed points (centri delle bolle)
	var seed_points = PackedVector2Array()
	var grid_cols = int(map_size / cell_size) + 2
	var grid_rows = int(map_size / cell_size) + 2

	for gy in range(grid_rows):
		for gx in range(grid_cols):
			var grid_x = gx * cell_size
			var grid_y = gy * cell_size
			seed_points.append(
				Vector2(grid_x + randf_range(0, cell_size), grid_y + randf_range(0, cell_size))
			)

	# Classifica i pixel in celle Voronoi
	var voronoi_cells = {}
	for y in range(0, int(map_size), int(cell_res)):
		for x in range(0, int(map_size), int(cell_res)):
			if get_noise_val(float(x), float(y)) > active_level.noise_threshold:
				var pos = Vector2(x, y)
				var closest_idx = _find_closest_seed(pos, seed_points)
				if closest_idx not in voronoi_cells:
					voronoi_cells[closest_idx] = []
				voronoi_cells[closest_idx].append(pos)

	# Genera bolle circolari
	var created_bubbles = {}
	for seed_idx in voronoi_cells.keys():
		var pixels = voronoi_cells[seed_idx]
		if pixels.size() < 4:
			continue

		var seed_point = seed_points[seed_idx]

		# Calcola il raggio medio delle bolle
		var max_dist = 0.0
		for pixel in pixels:
			var dist = seed_point.distance_to(pixel)
			if dist > max_dist:
				max_dist = dist

		if max_dist < 20.0:
			continue

		created_bubbles[str(seed_idx)] = true
		# Tutte le bolle usano lo stesso colore uniforme puro
		var base_color = uniform_color

		# Crea una bolla circolare
		_add_bubble_polygon(seed_point, max_dist * 1.2, base_color, active_level, seed_idx)


func _add_bubble_polygon(
	center: Vector2, radius: float, base_color: Color, _active_level, _seed_idx: int
) -> void:
	"""Crea un poligono circolare (bolla) con bordo evidente"""
	var segments = 32  # Numero di vertici per il cerchio
	var bubble_poly = PackedVector2Array()

	for i in range(segments):
		var angle = (i / float(segments)) * TAU
		var point = center + Vector2(cos(angle), sin(angle)) * radius
		bubble_poly.append(point)

	# Aggiungi il poligono della bolla
	poly_polygons.append(bubble_poly)

	var fill_color = base_color
	fill_color.a = 0.25  # Semi-trasparente per effetto bolla
	poly_polygon_colors.append(fill_color)

	# Outline della bolla - bordi più spessi e luminosi
	var outline = PackedVector2Array(bubble_poly)
	outline.append(bubble_poly[0])
	var outline_color = base_color.lightened(0.3)  # Più chiaro
	outline_color.a = 0.9  # Più opaco
	poly_outlines.append(
		{"points": outline, "color": outline_color, "width": 3.5, "is_boundary": false}
	)

	# Aggiungi shine (effetto bagnato) alla bolla
	var shine_radius = radius * 0.45
	var shine_offset = Vector2(-radius * 0.3, -radius * 0.3)
	var shine_pos = center + shine_offset
	var shine_circle = PackedVector2Array()
	for j in range(16):
		var angle = (j / 16.0) * TAU
		shine_circle.append(shine_pos + Vector2(cos(angle), sin(angle)) * shine_radius)

	if shine_circle.size() >= 3:
		# Aggiungi il cerchio shine come poligono riempito (non come outline)
		poly_polygons.append(shine_circle)
		var shine_color = Color.WHITE
		shine_color.a = 0.15
		poly_polygon_colors.append(shine_color)

	# Aggiungi collisioni ai bordi
	if is_instance_valid(static_body):
		var col_poly = CollisionPolygon2D.new()
		col_poly.polygon = bubble_poly
		static_body.add_child(col_poly)


func _find_closest_seed(pos: Vector2, seed_points: PackedVector2Array) -> int:
	"""Trova il seed più vicino a una posizione"""
	var closest_idx = 0
	var min_dist = INF
	for i in range(seed_points.size()):
		var dist = seed_points[i].distance_to(pos)
		if dist < min_dist:
			min_dist = dist
			closest_idx = i
	return closest_idx


func _add_voronoi_polygon(
	hull: PackedVector2Array, base_color: Color, cell_res: float, active_level
) -> void:
	"""Aggiunge un poligono Voronoi alla mappa"""
	var poly_fill_color = base_color
	poly_fill_color.a = 0.25
	poly_polygons.append(hull)
	poly_polygon_colors.append(poly_fill_color)

	# Determina se è boundary
	var center = Vector2.ZERO
	for p in hull:
		center += p
	center /= hull.size()

	var is_boundary = false
	for n in [
		Vector2(cell_res, 0), Vector2(-cell_res, 0), Vector2(0, cell_res), Vector2(0, -cell_res)
	]:
		if get_noise_val(center.x + n.x, center.y + n.y) <= active_level.noise_threshold:
			is_boundary = true
			break

	# Crea outline
	var outline = PackedVector2Array(hull)
	outline.append(hull[0])
	var outline_color = base_color
	outline_color.a = 0.9
	poly_outlines.append(
		{"points": outline, "color": outline_color, "width": 2.5 if is_boundary else 1.0}
	)

	# Crea collision polygon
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
	sorted_points.sort_custom(
		func(a, b):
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
