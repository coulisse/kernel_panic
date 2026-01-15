extends Resource
class_name LevelData

enum WorldShapeType { CURVES, SQUARE, HEX, DIAMONDS, VORONOI, BUBBLE }

@export var level_name: String = "Sector"
@export var enemy_count: int = 10
@export var noise_scale: float = 550.0
@export var world_mode: WorldShapeType = WorldShapeType.CURVES
@export var noise_threshold: float = 0.1
