class_name ColorScheme

var primary_color: Color  # Colore dominante della mappa
var accent_color: Color  # Colore accento per i bordi
var shadow_color: Color  # Colore ombra per le sfumature esterne
var polygon_color: Color  # Colore dei poligoni della mappa
var outline_color: Color  # Colore dei contorni esagoni/quadrati
var neon_color: Color  # Colore neon brillante

# Palette neon/futuristica (caricate da ProjectSettings)
var neon_colors: Array
var dark_bg_colors: Array


func initialize(level_index: int):
	"""
	Genera una palette neon/futuristica coerente basata su level_index.
	Colori spaziali e luminosi, con neon prominente sui bordi.
	Legge le palette da ProjectSettings.
	"""
	# Carica le palette da ProjectSettings
	neon_colors = ProjectSettings.get_setting("global/color_scheme/neon_colors", PackedColorArray())
	dark_bg_colors = ProjectSettings.get_setting(
		"global/color_scheme/dark_bg_colors", PackedColorArray()
	)

	# Carica i moltiplicatori da ProjectSettings
	var primary_mult_min = ProjectSettings.get_setting(
		"global/color_scheme/primary_multiplier_min", 1.5
	)
	var primary_mult_max = ProjectSettings.get_setting(
		"global/color_scheme/primary_multiplier_max", 2.0
	)
	var shadow_mult_min = ProjectSettings.get_setting(
		"global/color_scheme/shadow_multiplier_min", 1.0
	)
	var shadow_mult_max = ProjectSettings.get_setting(
		"global/color_scheme/shadow_multiplier_max", 1.5
	)
	var poly_mult_min = ProjectSettings.get_setting(
		"global/color_scheme/polygon_multiplier_min", 0.3
	)
	var poly_mult_max = ProjectSettings.get_setting(
		"global/color_scheme/polygon_multiplier_max", 0.5
	)
	var poly_alpha_min = ProjectSettings.get_setting("global/color_scheme/polygon_alpha_min", 0.5)
	var poly_alpha_max = ProjectSettings.get_setting("global/color_scheme/polygon_alpha_max", 0.75)
	var outline_bright_min = ProjectSettings.get_setting(
		"global/color_scheme/outline_brightness_min", 0.8
	)
	var outline_bright_max = ProjectSettings.get_setting(
		"global/color_scheme/outline_brightness_max", 1.0
	)
	var neon_bright_min = ProjectSettings.get_setting(
		"global/color_scheme/neon_brightness_min", 0.7
	)
	var neon_bright_max = ProjectSettings.get_setting(
		"global/color_scheme/neon_brightness_max", 1.0
	)
	var accent_bright_min = ProjectSettings.get_setting(
		"global/color_scheme/accent_brightness_min", 0.6
	)
	var accent_bright_max = ProjectSettings.get_setting(
		"global/color_scheme/accent_brightness_max", 1.0
	)
	var accent_mult_min = ProjectSettings.get_setting(
		"global/color_scheme/accent_multiplier_min", 0.9
	)
	var accent_mult_max = ProjectSettings.get_setting(
		"global/color_scheme/accent_multiplier_max", 1.0
	)

	# Fallback se le palette non sono caricate
	if neon_colors.is_empty():
		neon_colors = PackedColorArray(
			[
				Color.from_hsv(0.0, 1.0, 1.0),
				Color.from_hsv(0.15, 1.0, 1.0),
				Color.from_hsv(0.33, 1.0, 1.0),
				Color.from_hsv(0.5, 1.0, 1.0),
				Color.from_hsv(0.7, 1.0, 1.0),
				Color.from_hsv(0.85, 1.0, 1.0),
			]
		)

	if dark_bg_colors.is_empty():
		dark_bg_colors = PackedColorArray(
			[
				Color(0.05, 0.0, 0.15),
				Color(0.15, 0.03, 0.1),
				Color(0.05, 0.1, 0.08),
				Color(0.08, 0.12, 0.15),
				Color(0.1, 0.05, 0.15),
				Color(0.15, 0.08, 0.05),
			]
		)

	# Scegli una base dalla palette neon
	var neon_base = neon_colors[level_index % neon_colors.size()]
	# Scegli il corrispondente background scuro
	var dark_base = dark_bg_colors[level_index % dark_bg_colors.size()]

	var rng = RandomNumberGenerator.new()
	rng.seed = level_index * 12345 + randi()

	# Colore dominante: background scuro ma più luminoso
	primary_color = (
		dark_base
		* Color(
			rng.randf_range(primary_mult_min, primary_mult_max),
			rng.randf_range(primary_mult_min, primary_mult_max),
			rng.randf_range(primary_mult_min, primary_mult_max),
			1.0
		)
	)
	primary_color = primary_color.clamp()

	# Colore neon puro (brillantissimo per i bordi)
	neon_color = Color(
		clamp(neon_base.r + rng.randf_range(0.1, 0.3), neon_bright_min, neon_bright_max),
		clamp(neon_base.g + rng.randf_range(0.1, 0.3), neon_bright_min, neon_bright_max),
		clamp(neon_base.b + rng.randf_range(0.1, 0.3), neon_bright_min, neon_bright_max),
		1.0
	)

	# Colore accento: neon ma leggermente meno brillante
	var accent_base = neon_colors[(level_index + rng.randi_range(1, 3)) % neon_colors.size()]
	accent_color = Color(
		clamp(
			accent_base.r * rng.randf_range(accent_mult_min, accent_mult_max),
			accent_bright_min,
			accent_bright_max
		),
		clamp(
			accent_base.g * rng.randf_range(accent_mult_min, accent_mult_max),
			accent_bright_min,
			accent_bright_max
		),
		clamp(
			accent_base.b * rng.randf_range(accent_mult_min, accent_mult_max),
			accent_bright_min,
			accent_bright_max
		),
		1.0
	)

	# Colore ombra: scuro ma con più luminosità
	shadow_color = (
		dark_base
		* Color(
			rng.randf_range(shadow_mult_min, shadow_mult_max),
			rng.randf_range(shadow_mult_min, shadow_mult_max),
			rng.randf_range(shadow_mult_min, shadow_mult_max),
			1.0
		)
	)
	shadow_color = shadow_color.clamp()

	# Colore poligoni: più luminosi per contrasto vivace
	var polygon_base = neon_colors[(level_index + rng.randi_range(2, 5)) % neon_colors.size()]
	polygon_color = Color(
		polygon_base.r * rng.randf_range(poly_mult_min, poly_mult_max),
		polygon_base.g * rng.randf_range(poly_mult_min, poly_mult_max),
		polygon_base.b * rng.randf_range(poly_mult_min, poly_mult_max),
		rng.randf_range(poly_alpha_min, poly_alpha_max)
	)

	# Colore contorni: NEON PURO massimo contrasto sui bordi
	var outline_base = neon_colors[(level_index + rng.randi_range(3, 6)) % neon_colors.size()]
	outline_color = Color(
		clamp(outline_base.r + rng.randf_range(0.2, 0.4), outline_bright_min, outline_bright_max),
		clamp(outline_base.g + rng.randf_range(0.2, 0.4), outline_bright_min, outline_bright_max),
		clamp(outline_base.b + rng.randf_range(0.2, 0.4), outline_bright_min, outline_bright_max),
		1.0
	)

	Log.debug(
		(
			"ColorScheme Level %d - Neon: %s | Background: %s | Primary: %s | Outline: %s"
			% [level_index, neon_base, dark_base, primary_color, outline_color]
		)
	)


func get_wall_color() -> Color:
	"""Colore principale dei muri/bordi"""
	return primary_color


func get_shadow_color() -> Color:
	"""Colore delle ombre esterne (sfumatura spaziale)"""
	return shadow_color


func get_accent_color() -> Color:
	"""Colore accento per contrasto"""
	return accent_color


func get_polygon_color() -> Color:
	"""Colore dei poligoni della mappa"""
	return polygon_color


func get_outline_color() -> Color:
	"""Colore dei contorni (esagoni/quadrati)"""
	return outline_color


func get_neon_color() -> Color:
	"""Colore neon brillante"""
	return neon_color


func get_black() -> Color:
	"""Nero puro per i bordi più scuri"""
	return Color.BLACK
