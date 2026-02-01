extends ItemData
class_name ItemDataWeapon

#All weapons are showed in vertical front position. Also the sprite must be designed accordingly.
#The firing direction is then handled via the "fire_relative_direction" property.

enum Mount { FRONT, RIGHT, REAR, LEFT }
enum Direction { FRONT, RIGHT, REAR, LEFT, FRONT_DIAGONALS, REAR_DIAGONALS, ALL_DIAGONALS, SPREAD3, CIRCLE }

@export_group("Weapon Config")
@export var mount_points: Array[Mount] = [Mount.FRONT]
# Directions relative to the mount point where bullets are fired
@export var fire_relative_direction: Array[Direction] = [Direction.FRONT]

@export_group("Bullet")
@export var bullet_sprite: Texture2D
@export var bullet_speed: float = 800.0
@export var bullet_scene: PackedScene
@export var bullet_tip_offset: float = 0.0 # offset extra in pixel dalla punta della sprite
@export_range(1, 3) var parallel_shot_number: int = 1
@export_range(1, 100) var base_damage: int = 1
@export_range(0.1, 10.0) var base_fire_rate: float = 1.0  # Userei float per il tempo tra colpi

@export_group("Audio")
@export var shoot_sound: AudioStream = preload("res://assets/sound/HIT_METAL_WRENCH_HEAVIEST_02.wav")
