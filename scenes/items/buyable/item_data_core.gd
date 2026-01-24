extends ItemData
class_name ItemDataCore

# Definiamo cosa va a influenzare questo oggetto core
enum CoreType { SPEED, SHIELD, SHIELD_REGEN, MAP, ACCELERATION, TURN_SPEED }

@export_group("ItemCore")
@export var core_type: CoreType = CoreType.SPEED

## Il valore dell'incremento (es. +10 alla velocità o +1 allo scudo)
@export var bonus_value: float = 0.0

## Se l'oggetto è un upgrade unico (es. la Mappa) o incrementale (es. la Velocità)
@export var is_stackable: bool = false

## Livello massimo raggiungibile per questo specifico potenziamento core
@export var max_level: int = 3


# Sovrascriviamo l'init o usiamo un controllo per assicurarci che
# gli oggetti CORE non siano rivendibili per errore
func _init() -> void:
	category = Category.CORE
	is_sellable = false
