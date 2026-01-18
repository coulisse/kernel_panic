extends ItemData
class_name ItemDataWeapon

enum Mount { FRONT, RIGHT, REAR, LEFT, BOTH_SIDES }
enum Direction { N, NE, E, SE, S, SW, W, NW, SPREAD3, CIRCLE }

@export_group("Base Stats")
@export_range(1, 3) var parallel_shot_number: int = 1
@export_range(1, 100) var base_damage: int = 1
@export_range(0.1, 10.0) var base_fire_rate: float = 1.0  # Userei float per il tempo tra colpi

@export_group("Weapon Config")
@export var mount_point: Mount = Mount.FRONT
@export var fire_direction: Direction = Direction.N
