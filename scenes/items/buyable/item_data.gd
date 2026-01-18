extends Resource
class_name ItemData

enum Category { WEAPON, CORE }

@export_group("Base Info")
@export var name: String = ""
@export var category: Category = Category.WEAPON
@export var sprite: Texture2D
@export var description: String = ""

@export_group("Economy")
@export var price: int = 0
@export var is_sellable: bool = true
# Il costo base dei potenziamenti, potrebbe scalare con i livelli
@export var upgrade_cost_base: int = 3

@export_group("Limits")
# Quanti upgrade può ricevere in totale (N volte come dicevi)
@export_range(0, 10) var max_upgrade_levels: int = 3
