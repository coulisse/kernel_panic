extends ItemData
class_name ItemDataWeapon
enum Mount { FRONT, LEFT, RIGHT, REAR }
enum Direction { N, NE, E, SE, S, SW, W, NW, SPREAD3, CIRCLE }
@export_group("Weapon")
@export var projectile_scene: PackedScene
@export var fire_rate_multiplier: float = 1.0
@export var mount_point: Mount = Mount.FRONT
@export var fire_direction: Direction = Direction.N
@export_range(1, 3) var parallel_shot_number: int = 1
@export_range(1, 100) var damage: int = 10
