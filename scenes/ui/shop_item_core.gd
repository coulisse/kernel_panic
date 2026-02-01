extends HBoxContainer

# Script for individual core upgrade item in shop

@onready var icon = $Panel/MarginContainer/HBoxContainer/Icon
@onready var name_label = $Panel/MarginContainer/HBoxContainer/VBox/NameLabel
@onready var progress_bar = $Panel/MarginContainer/HBoxContainer/VBox/HBoxContainer/ProgressBar
@onready var upgrade_button = $Panel/MarginContainer/HBoxContainer/VBox/HBoxContainer/UpgradeButton

signal upgrade_requested(type_key: ItemDataCore.CoreType, display_name: String)
signal label_clicked(event: InputEvent, core_item: ItemDataCore)

var core_type: ItemDataCore.CoreType
var display_name: String
var core_item: ItemDataCore

func set_data(type_key: ItemDataCore.CoreType, item_name: String, stackable: bool, level: int, max_level: int, price: int, description: String, sprite: Texture2D = null, core_item_ref: ItemDataCore = null):
	core_type = type_key
	display_name = item_name
	core_item = core_item_ref
	
	if sprite and icon:
		icon.texture = sprite
	if name_label:
		name_label.text = item_name
		name_label.tooltip_text = description + "\nPrice: " + str(price) + "[ kb ]"
	if name_label:
		name_label.text = item_name
		name_label.tooltip_text = description + "\nPrice: " + str(price) + "[ kb ]"
	if progress_bar:
		progress_bar.max_value = max_level if stackable else 1
		progress_bar.value = level
		if progress_bar.value >= progress_bar.max_value:
			if upgrade_button:
				upgrade_button.disabled = true
				upgrade_button.text = ""
			if icon:
				icon.modulate = Color(1, 1, 1, 0.5)
			if name_label:
				name_label.modulate = Color(0.85, 0.85, 0.85, 1)
		else:
			if upgrade_button:
				upgrade_button.disabled = false
				upgrade_button.text = ""
			if icon:
				icon.modulate = Color(1, 1, 1, 1)
			if name_label:
				name_label.modulate = Color(1, 1, 1, 1)
	if upgrade_button:
		upgrade_button.tooltip_text = "Price: " + str(price) + " kb"

func _on_upgrade_button_pressed():
	emit_signal("upgrade_requested", core_type, display_name)

func _on_name_label_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		emit_signal("label_clicked", event, core_item)
