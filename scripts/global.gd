extends Node


# Registra le proprietà di debug con hint per rendere la UI più user-friendly
func _ready():
	# Hint per force_world_mode: lista di scelta
	ProjectSettings.set_as_basic("global/debug/force_world_mode", true)

	# Registra hint per i settings di debug
	var property_info = {
		"force_world_mode":
		{
			"type": TYPE_STRING,
			"hint": PROPERTY_HINT_ENUM,
			"hint_string": "CURVES,SQUARE,HEX,DIAMONDS"
		}
	}
