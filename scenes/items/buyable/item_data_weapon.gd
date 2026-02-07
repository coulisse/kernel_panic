extends ItemData
class_name ItemDataWeapon

#All weapons are showed in vertical front position. Also the sprite must be designed accordingly.
#The firing direction is then handled via the "fire_relative_direction" property.

enum Mount { FRONT, RIGHT, REAR, LEFT }
enum Direction { FRONT, RIGHT, REAR, LEFT, FRONT_DIAGONALS, REAR_DIAGONALS, ALL_DIAGONALS, SPREAD3, CIRCLE }

@export_group("Weapon Config")
@export var mount_points: Array[Mount] = [Mount.FRONT]
# Direction the weapon sprite is facing (used for rotation)
@export var sprite_direction: Mount = Mount.FRONT
# Directions relative to the mount point where bullets are fired
@export var fire_relative_direction: Array[Direction] = [Direction.FRONT]

@export_group("Bullet")
@export var bullet_sprite: Texture2D
@export var bullet_speed: float = 800.0
@export var bullet_scene: PackedScene
@export var fire_point: Vector2 = Vector2(0, -16) # local to weapon sprite (0,0 center)
@export_range(1, 3) var parallel_shot_number: int = 1
@export_range(1, 100) var base_damage: int = 1
@export_range(0.1, 10.0) var base_fire_rate: float = 1.0  # Userei float per il tempo tra colpi

@export_group("Audio")
@export var shoot_sound: AudioStream = preload("res://assets/sound/HIT_METAL_WRENCH_HEAVIEST_02.wav")


## Utility methods for rotation calculation

static func mount_to_angle(mount: Mount) -> float:
	"""Converte una direzione Mount in angolo (radianti). FRONT=0, RIGHT=PI/2, etc."""
	match mount:
		Mount.FRONT: return 0.0
		Mount.RIGHT: return PI / 2
		Mount.REAR: return PI
		Mount.LEFT: return 3 * PI / 2
	return 0.0


static func mount_to_degrees(mount: Mount) -> float:
	"""Converte una direzione Mount in angolo (gradi). FRONT=0, RIGHT=90, etc."""
	match mount:
		Mount.FRONT: return 0.0
		Mount.RIGHT: return 90.0
		Mount.REAR: return 180.0
		Mount.LEFT: return 270.0
	return 0.0


func get_rotation_for_mount(mount: Mount) -> float:
	"""Calcola la rotazione in radianti per montare l'arma su un mount point."""
	return mount_to_angle(mount) - mount_to_angle(sprite_direction)


func get_rotation_degrees_for_mount(mount: Mount) -> float:
	"""Calcola la rotazione in gradi per montare l'arma su un mount point."""
	return mount_to_degrees(mount) - mount_to_degrees(sprite_direction)
