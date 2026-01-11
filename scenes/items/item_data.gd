extends Resource
class_name ItemData

enum Category { WEAPON, UTILITY }

@export var name: String = ""
@export var category: Category = Category.WEAPON
@export var sprite: Texture2D
@export var price: int = 0
@export var is_purchasable: bool = true
@export var is_sellable: bool = true
@export var description: String = ""
