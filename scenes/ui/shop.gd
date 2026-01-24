extends Control

# Shop system for purchasing weapons, upgrades, and utilities

const SLOT_COUNT = 4
const DRAG_PREVIEW_SIZE = Vector2(64, 64)
const SHOP_ITEM_SCENE = preload("res://scenes/ui/shop_item.tscn")
const SHOP_ITEM_CORE_SCENE = preload("res://scenes/ui/shop_item_core.tscn")

# Shop data
var available_items: Array[ItemData] = []
var equipped_weapons: Array = []  # Will hold weapon data for each slot
var inventory_items: Array[ItemData] = []  # All items loaded (legacy)
var weapon_items: Array[ItemDataWeapon] = []  # Buyable weapons for right panel
var core_items: Array[ItemDataCore] = []  # Core upgrades for left panel
var weapon_upgrades: Array = []  # Will hold upgrade data for each slot: {"fire_rate_level": int, "damage_level": int, "energy_used": int}
var max_energy_per_weapon: int = 10  # Maximum energy capacity per weapon
var core_upgrades: Dictionary = {
	"speed": {"level": 0, "max_level": 5},
	"shield": {"level": 0, "max_level": 5},
	"shield_regen": {"level": 0, "max_level": 5},
	"map": {"level": 0, "max_level": 1},  # Map is one-time purchase
	"acceleration": {"level": 0, "max_level": 3},
	"turn_speed": {"level": 0, "max_level": 3}
}

var player: CharacterBody2D  
var _current_money: int = 1000  # Monete interne al shop

# Metodo per impostare le monete iniziali
func set_money(amount: int):
	_current_money = amount
	update_credits_display()

# Metodo per ottenere le monete finali
func get_money() -> int:
	return _current_money  

# UI References
@onready var weapon_slots: Array = [
	$HFlowContainer/CenterPanel/MarginContainer/VBoxContainer/Content/WeaponSlotFront,
	$HFlowContainer/CenterPanel/MarginContainer/VBoxContainer/Content/WeaponSlotRight,
	$HFlowContainer/CenterPanel/MarginContainer/VBoxContainer/Content/WeaponSlotRear,
	$HFlowContainer/CenterPanel/MarginContainer/VBoxContainer/Content/WeaponSlotLeft
]
@onready
var inventory_container = $HFlowContainer/InventoryPanel/MarginContainer/VBoxContainer/ScrollContainer/InventoryContainer
@onready
var core_upgrades_container = $HFlowContainer/CoreUpgradesPanel/MarginContainer/VBoxContainer/CoreUpgradesContainer
@onready var credits_label = $CreditsPanel/CreditsLabel
@onready var return_button = $ReturnButton
@onready var confirmation_dialog = $ConfirmationDialog
@onready var description_label = $HFlowContainer/DescriptionPanel/MarginContainer/VBoxContainer/ScrollContainer/DescriptionLabel
@onready var name_label = $HFlowContainer/DescriptionPanel/MarginContainer/VBoxContainer/Header/Label


# Drag and drop state
var dragged_item: ItemData = null
var dragged_from_inventory: bool = false
var dragged_slot_index: int = -1
var selected_item: ItemData = null
signal shop_closed


func _ready():
	# Initialize arrays
	equipped_weapons.resize(SLOT_COUNT)
	equipped_weapons.fill(null)
	weapon_upgrades.resize(SLOT_COUNT)
	for i in range(SLOT_COUNT):
		weapon_upgrades[i] = {"fire_rate_level": 0, "damage_level": 0, "energy_used": 0}

	# Set spaceship visual properties to match the player
	load_available_items()
	setup_ui()
	update_credits_display()
	update_core_display()
	
	# Load data from player
	_load_data_from_player()

#	call_deferred("_log_inventory_layout")

	# Connect signals
	return_button.pressed.connect(_on_return_pressed)
	confirmation_dialog.confirmed.connect(_on_confirmation_confirmed)
	confirmation_dialog.canceled.connect(_on_confirmation_canceled)

	process_mode = Node.PROCESS_MODE_ALWAYS


func _load_data_from_player():
	var player_node = get_tree().get_first_node_in_group("player")
	if not player_node:
		Log.debug("Player not found, using default shop data")
		return
	
	# Load equipped_weapons
	var player_weapons = player_node.get_equipped_weapons()
	for i in range(min(SLOT_COUNT, player_weapons.size())):
		equipped_weapons[i] = player_weapons[i]["weapon"]
		weapon_upgrades[i] = {
			"fire_rate_level": player_weapons[i]["fire_rate_level"],
			"damage_level": player_weapons[i]["damage_level"],
			"energy_used": player_weapons[i]["energy_used"]
		}
	
	# Load core_upgrades
	var player_upgrades = player_node.get_core_upgrades()
	var reverse_key_mapping = {
		"speed": "speed",
		"shield": "shield",
		"shield_regen": "shield_regen",		
		"map": "map",
		"acceleration": "acceleration",
		"turn_speed": "turn_speed"
	}
	for player_key in player_upgrades.keys():
		var shop_key = reverse_key_mapping.get(player_key, player_key)
		if core_upgrades.has(shop_key):
			var value = player_upgrades[player_key]
			# Usa is_stackable per decidere se boolean o numerico
			var is_stackable = true
			for core_item in core_items:
				if _core_type_key(core_item.core_type) == shop_key:
					is_stackable = core_item.is_stackable
					break
			if is_stackable:
				core_upgrades[shop_key]["level"] = int(value)
			else:
				core_upgrades[shop_key]["level"] = 1 if value else 0
	
	# Update UI after loading
	update_credits_display()
	update_core_display()
	for i in range(SLOT_COUNT):
		update_slot_display(i)

func load_available_items():
	# Load all .tres files from res://scenes/items/buyable/
	var dir = DirAccess.open("res://scenes/items/buyable/")
	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		while file_name != "":
			if file_name.ends_with(".tres"):
				var resource_path = "res://scenes/items/buyable/" + file_name
				var item = load(resource_path) as ItemData
				if item:
					available_items.append(item)
					inventory_items.append(item)
					# Classify into weapons vs core
					if item.category == ItemData.Category.WEAPON and item is ItemDataWeapon:
						weapon_items.append(item as ItemDataWeapon)
					elif item.category == ItemData.Category.CORE and item is ItemDataCore:
						core_items.append(item as ItemDataCore)
			file_name = dir.get_next()

	# Sync core max levels from loaded core items
	_sync_core_max_levels_from_items()


func setup_ui():
	# Setup weapon slots - connect their signals
	for i in range(SLOT_COUNT):
		var slot = weapon_slots[i]
		slot.upgrade_fire_rate_requested.connect(_on_upgrade_fire_rate)
		slot.upgrade_damage_requested.connect(_on_upgrade_damage)
		slot.slot_clicked.connect(_on_weapon_slot_clicked)
		# weapon_equipped and weapon_removed signals could be connected here if needed

	# Setup inventory (right panel) with WEAPON items only
	# Use TextureRect instead of TextureButton for proper drag&drop
	for idx in range(weapon_items.size()):
		var item: ItemDataWeapon = weapon_items[idx]
		var item_node = SHOP_ITEM_SCENE.instantiate()
		item_node.mouse_filter = Control.MOUSE_FILTER_PASS  # Allow drag & drop to work
		item_node.add_to_group("inventory_item")  # Group for identification
		item_node.set_meta("inventory_index", idx)
		item_node.set_meta("item", item)
		item_node.gui_input.connect(_on_inventory_item_clicked.bind(item))

		var icon = item_node.get_node("MarginContainer/Icon")
		icon.texture = item.sprite
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.add_to_group("inventory_item")  # So hover on icon still counts
		icon.set_meta("inventory_index", idx)
		icon.set_meta("item", item)



		inventory_container.add_child(item_node)

	# Default description
	_set_default_description()

	# Populate core items (left panel) dynamically with upgrade buttons
	_populate_core_items_ui()


func update_credits_display():
	credits_label.text = str(_current_money) + " kb"


func _set_default_description():
	description_label.text = "Select an item to see description..."
	name_label.text = "DESCRIPTION"


func _update_description_for_item(item: ItemData):
	if item == null:
		_set_default_description()
		return
	var text := ""
	
	name_label.text = item.name

	# Dynamically extract properties
	var excluded_props = ["category", "sprite", "name"]
	var base_props = []
	var specific_props = []

	# Get base properties from ItemData
	var base_item = ItemData.new()
	var base_prop_list = base_item.get_property_list()
	var base_prop_names = []
	for prop in base_prop_list:
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			base_prop_names.append(prop["name"])

	var prop_list = item.get_property_list()
	for prop in prop_list:
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop["name"] in excluded_props:
			if prop["name"] in base_prop_names:
				base_props.append(prop["name"])
			else:
				specific_props.append(prop["name"])

	# Display base properties
	if base_props.size() > 0:
		for prop in base_props:
			text = _add_property_to_text(text, prop, item)

	# Display specific properties
	if specific_props.size() > 0:
		if base_props.size() > 0:
			text += "\n"
		for prop in specific_props:
			text = _add_property_to_text(text, prop, item)

	description_label.text = text


func _format_property_name(prop_name: String) -> String:
	var formatted = prop_name.replace("_", " ")
	if formatted.length() > 0:
		formatted = formatted[0].to_upper() + formatted.substr(1)
	return formatted


func _add_property_to_text(text: String, prop: String, item: ItemData) -> String:
	var value = item.get(prop)
	if value != null and str(value) != "" and str(value) != "<null>":
		text += _format_property_name(prop) + ": " + str(value) + "\n"
	return text


func _build_drag_preview(texture: Texture2D, _grab_pos: Vector2) -> Control:
	var preview_holder = Control.new()
	preview_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var tex_size = texture.get_size() if texture else DRAG_PREVIEW_SIZE
	if tex_size == Vector2.ZERO:
		tex_size = DRAG_PREVIEW_SIZE

	# Center the preview on the cursor regardless of click point to avoid drift
	var half = tex_size * 0.5

	var tex_rect = TextureRect.new()
	tex_rect.texture = texture
	tex_rect.custom_minimum_size = tex_size
	tex_rect.size = tex_size
	tex_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tex_rect.position = -half

	preview_holder.add_child(tex_rect)
	preview_holder.custom_minimum_size = tex_size
	preview_holder.size = tex_size


	return preview_holder


func _get_drag_data(_at_position: Vector2):
	var dragged_control = get_viewport().gui_get_hovered_control()

	# Cerca il nodo con gruppo/metadati risalendo la gerarchia
	var inventory_node = dragged_control
	while inventory_node and not (inventory_node.is_in_group("inventory_item") and inventory_node.has_meta("item")):
		inventory_node = inventory_node.get_parent()

	if inventory_node and inventory_node.is_in_group("inventory_item") and inventory_node.has_meta("item"):
		dragged_item = inventory_node.get_meta("item")
		if dragged_item == null:
			return null
		dragged_from_inventory = true
		dragged_slot_index = -1

		# Usa una copia visuale del nodo ShopItem come drag preview
		var preview = null
		if inventory_node:
			preview = inventory_node.duplicate()
			# Rimuovi metadati che potrebbero interferire
			preview.set_meta("item", null)
			preview.set_meta("inventory_index", -1)
			# Disabilita interazione
			preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		else:
			preview = _build_drag_preview(dragged_item.sprite, Vector2.ZERO)
		set_drag_preview(preview)
		_update_slots_indicator_for_item(dragged_item, true)
		return {"item": dragged_item, "from_inventory": true}

	# Check if dragging from weapon slot
	for i in range(weapon_slots.size()):
		var slot = weapon_slots[i]
		if slot == dragged_control or (dragged_control and slot.is_ancestor_of(dragged_control)):
			if equipped_weapons[i] != null:
				dragged_item = equipped_weapons[i]
				dragged_from_inventory = false
				dragged_slot_index = i

				var preview = _build_drag_preview(dragged_item.sprite, Vector2.ZERO)
				set_drag_preview(preview)
				_update_slots_indicator_for_item(dragged_item, false)
				return {"item": dragged_item, "from_inventory": false, "slot_index": i}

	return null


func _can_drop_data(_at_position: Vector2, data) -> bool:
	if data == null or not data is Dictionary:
		return false

	var hovered = get_viewport().gui_get_hovered_control()

	# Allow drop on weapon slots
	for slot in weapon_slots:
		if slot == hovered or (hovered and slot.is_ancestor_of(hovered)):
			# Check if we have a dragged item and if it can be mounted here
			var slot_index = weapon_slots.find(slot)
			if dragged_item and not _can_mount_item_in_slot(dragged_item, slot_index):
				return false
			return true

	# Allow drop on inventory container or its children
	if inventory_container == hovered or (hovered and inventory_container.is_ancestor_of(hovered)):
		return true

	# Allow drop anywhere in the Shop control itself
	if hovered == self or (hovered and is_ancestor_of(hovered)):
		return true

	return false


func _drop_data(_at_position: Vector2, data):
	if not data or not data is Dictionary:
		return

	var hovered = get_viewport().gui_get_hovered_control()

	# Determine drop target - check weapon slots first
	var drop_slot_index = -1
	var dropping_to_inventory = false

	# Check if we're hovering over a weapon slot or its children
	for i in range(weapon_slots.size()):
		var slot = weapon_slots[i]
		if slot == hovered or (hovered and slot.is_ancestor_of(hovered)):
			drop_slot_index = i
			break

	# Check if hovering over inventory
	if drop_slot_index < 0:  # Only check if not already on a slot
		if (
			inventory_container == hovered
			or (hovered and inventory_container.is_ancestor_of(hovered))
		):
			dropping_to_inventory = true

	# Handle drop
	# DEBUG: log data dictionary per vendita
	# (empty if block removed)

	if data.get("from_inventory", false) and drop_slot_index >= 0:
		var item = data.get("item")
		if item:
			# Check if item can be mounted in this slot
			if not _can_mount_item_in_slot(item, drop_slot_index):
				return

			if equipped_weapons[drop_slot_index] == null:
				show_confirmation(
					"Buy " + item.name + " for " + str(item.price) + " kb?",
					"buy_to_slot",
					{"slot_index": drop_slot_index, "item": item}
				)
			else:
				show_confirmation(
					"Replace weapon with " + item.name + " for " + str(item.price) + " kb?",
					"buy_to_slot",
					{"slot_index": drop_slot_index, "item": item}
				)

	elif not data.get("from_inventory", false) and dropping_to_inventory:
		var item = data.get("item")
		var slot_idx = data.get("slot_index", -1)
		if item and slot_idx >= 0:
			var sell_price = calculate_sell_price(item)
			show_confirmation(
				"Sell " + item.name + " for " + str(sell_price) + " kb?",
				"sell_to_inventory",
				{"weapon_data": item, "slot_index": slot_idx}
			)

	elif not data.get("from_inventory", false) and drop_slot_index >= 0:
		var from_slot = data.get("slot_index", -1)
		if from_slot >= 0 and from_slot != drop_slot_index:
			show_confirmation(
				"Move weapon to this slot?",
				"move_weapon",
				{"from_slot": from_slot, "to_slot": drop_slot_index}
			)


func show_confirmation(message: String, action: String, data: Dictionary = {}):
	confirmation_dialog.dialog_text = message
	confirmation_dialog.set_meta("action", action)
	confirmation_dialog.set_meta("data", data)
	confirmation_dialog.popup_centered()


func _on_confirmation_confirmed():
	var action = confirmation_dialog.get_meta("action")
	var data = confirmation_dialog.get_meta("data")

	match action:
		"buy_to_slot":
			buy_item_to_slot(data["slot_index"], data["item"])
		"sell_to_inventory":
			sell_weapon_to_inventory(data["weapon_data"], data["slot_index"])
		"move_weapon":
			move_weapon_between_slots(data["from_slot"], data["to_slot"])
		"upgrade_fire_rate":
			_perform_weapon_upgrade(data["slot_index"], "fire_rate")
		"upgrade_damage":
			_perform_weapon_upgrade(data["slot_index"], "damage")
		"upgrade_core":
			upgrade_core(data["type"])
			Log.debug("Upgraded core:", data["type"])


func _on_confirmation_canceled():
	reset_drag_state()


func buy_item_to_slot(slot_index: int, item: ItemData):
	if _current_money >= item.price:
		_current_money -= item.price
		equipped_weapons[slot_index] = item
		# Reset upgrades for new weapon
		weapon_upgrades[slot_index] = {"fire_rate_level": 0, "damage_level": 0, "energy_used": 0}
		update_slot_display(slot_index)
		update_credits_display()
		Log.debug("Bought ", item.name, " for slot ", slot_index)
		_update_description_for_item(item)
	else:
		Log.debug("Not enough credits!")

	reset_drag_state()


func sell_weapon_to_inventory(weapon_data: ItemData, slot_index: int):
	var sell_price = calculate_sell_price(weapon_data)
	_current_money += sell_price
	equipped_weapons[slot_index] = null
	# Reset upgrades when selling
	weapon_upgrades[slot_index] = {"fire_rate_level": 0, "damage_level": 0, "energy_used": 0}
	update_slot_display(slot_index)
	update_credits_display()
	Log.debug("Sold ", weapon_data.name, " for ", sell_price, " kb")
	_set_default_description()

	reset_drag_state()


func move_weapon_between_slots(from_slot: int, to_slot: int):
	var temp_weapon = equipped_weapons[to_slot]
	var temp_upgrades = weapon_upgrades[to_slot].duplicate()

	equipped_weapons[to_slot] = equipped_weapons[from_slot]
	weapon_upgrades[to_slot] = weapon_upgrades[from_slot].duplicate()

	equipped_weapons[from_slot] = temp_weapon
	weapon_upgrades[from_slot] = temp_upgrades

	update_slot_display(from_slot)
	update_slot_display(to_slot)

	reset_drag_state()


func calculate_sell_price(weapon_data: ItemData) -> int:
	var base_price = weapon_data.price
	var upgrade_value = 0

	# Find which slot this weapon is in
	var slot_index = -1
	for i in range(equipped_weapons.size()):
		if equipped_weapons[i] == weapon_data:
			slot_index = i
			break

	if slot_index >= 0:
		var upgrades = weapon_upgrades[slot_index]
		# Calculate upgrade value (half of what was spent)
		var fire_rate_cost = 0
		var damage_cost = 0

		for level in range(1, upgrades["fire_rate_level"] + 1):
			fire_rate_cost += weapon_data.upgrade_cost_base * level

		for level in range(1, upgrades["damage_level"] + 1):
			damage_cost += weapon_data.upgrade_cost_base * level

		upgrade_value = (fire_rate_cost + damage_cost) / 2.0

	return int((base_price + upgrade_value) / 2.0)


func update_slot_display(slot_index: int):
	var slot = weapon_slots[slot_index]

	if equipped_weapons[slot_index] != null:
		var weapon = equipped_weapons[slot_index] as ItemDataWeapon
		if weapon == null:
			Log.debug("Slot", slot_index, "has non-weapon data; skipping display")
			return

		# Update weapon display using slot's internal method
		slot.set_weapon(weapon)
		slot.upgrade_data = weapon_upgrades[slot_index]
	else:
		# Clear the slot
		slot.clear_weapon()


func _calculate_upgrade_cost(slot_index: int, upgrade_type: String) -> int:
	var weapon = equipped_weapons[slot_index] as ItemDataWeapon
	var current_level = weapon_upgrades[slot_index][upgrade_type + "_level"]
	return weapon.upgrade_cost_base * (current_level + 1)


func _can_upgrade_weapon(slot_index: int, upgrade_type: String) -> bool:
	if equipped_weapons[slot_index] == null:
		Log.debug("ERROR: No weapon in slot:", slot_index)
		return false
	
	var weapon = equipped_weapons[slot_index] as ItemDataWeapon
	var current_level = weapon_upgrades[slot_index][upgrade_type + "_level"]
	var current_energy = weapon_upgrades[slot_index]["energy_used"]
	
	if current_level >= weapon.max_upgrade_levels or current_energy >= max_energy_per_weapon:
		Log.debug("Cannot upgrade: max level reached or insufficient energy capacity")
		return false
	
	var upgrade_cost = _calculate_upgrade_cost(slot_index, upgrade_type)
	var energy_cost = 2
	show_confirmation(
		"Upgrade " + upgrade_type.replace("_", " ").capitalize() + " to level " + str(current_level + 1) + " for " + str(upgrade_cost) + " kb?\nEnergy cost: " + str(energy_cost),
		"upgrade_" + upgrade_type,
		{"slot_index": slot_index}
	)
	return true


func _perform_weapon_upgrade(slot_index: int, upgrade_type: String):
	var _weapon = equipped_weapons[slot_index] as ItemDataWeapon
	var upgrade_cost = _calculate_upgrade_cost(slot_index, upgrade_type)
	
	if _current_money >= upgrade_cost:
		_current_money -= upgrade_cost
		weapon_upgrades[slot_index][upgrade_type + "_level"] += 1
		weapon_upgrades[slot_index]["energy_used"] += 2
		update_credits_display()
		update_slot_display(slot_index)
		Log.debug("Upgraded " + upgrade_type + " for slot ", slot_index, " to level ", weapon_upgrades[slot_index][upgrade_type + "_level"])
	else:
		Log.debug("Not enough credits for upgrade!")


func reset_drag_state():
	dragged_item = null
	dragged_from_inventory = false
	dragged_slot_index = -1
	_clear_slots_indicator()


func _on_upgrade_fire_rate(slot_index: int):
	Log.debug("_on_upgrade_fire_rate called for slot:", slot_index)
	_can_upgrade_weapon(slot_index, "fire_rate")


func _on_upgrade_damage(slot_index: int):
	_can_upgrade_weapon(slot_index, "damage")


func upgrade_core(type: String):
	var upgrade_cost = _get_core_upgrade_cost(type)

	if _current_money >= upgrade_cost:
		_current_money -= upgrade_cost
		core_upgrades[type]["level"] += 1
		update_credits_display()
		update_core_display()
		Log.debug("Upgraded ", type, " to level ", core_upgrades[type]["level"])
	else:
		Log.debug("Not enough credits for ", type, " upgrade!")


func update_core_display():
	# Update button texts to show current levels
	# Update dynamic core buttons if present
	var core_container = $HFlowContainer/CoreUpgradesPanel/MarginContainer/VBoxContainer/CoreUpgradesContainer/VBoxContainer
	for item_node in core_container.get_children():
		var btn = null
		# Cerca il nodo UpgradeButton nella struttura attesa
		if item_node.has_node("Panel/MarginContainer/HBoxContainer/VBox/UpgradeButton"):
			btn = item_node.get_node("Panel/MarginContainer/HBoxContainer/VBox/UpgradeButton")
		elif item_node.has_node("Panel/MarginContainer/VBox/UpgradeButton"):
			btn = item_node.get_node("Panel/MarginContainer/VBox/UpgradeButton")
		if btn and btn.has_meta("type_key"):
			var tk: String = btn.get_meta("type_key")
			var lvl = core_upgrades[tk]["level"]
			var max_lvl = core_upgrades[tk]["max_level"]
			var stackable = true
			for core_item in core_items:
				if _core_type_key(core_item.core_type) == tk:
					stackable = core_item.is_stackable
					break
			btn.text = _get_core_button_text(stackable, lvl, max_lvl)

# Helper to get button text for core item
func _get_core_button_text(stackable: bool, lvl: int, max_lvl: int) -> String:
	if stackable:
		return "OWNED" if lvl > 0 else "+"
	else:
		return "+" + str(lvl) + "/" + str(max_lvl)


func _core_type_key(t: ItemDataCore.CoreType) -> String:
	match t:
		ItemDataCore.CoreType.SPEED:
			return "speed"
		ItemDataCore.CoreType.SHIELD:
			return "shield"
		ItemDataCore.CoreType.SHIELD_REGEN:
			return "shield_regen"			
		ItemDataCore.CoreType.MAP:
			return "map"
		ItemDataCore.CoreType.ACCELERATION:
			return "acceleration"
		ItemDataCore.CoreType.TURN_SPEED:
			return "turn_speed"
		_:
			return "unknown"

func _get_core_upgrade_cost(type_key: String) -> int:
	# Find the corresponding core item
	for core_item in core_items:
		var tk = _core_type_key(core_item.core_type)
		if tk == type_key:
			if core_item.is_stackable:
				return core_item.price
			else:
				return core_item.upgrade_cost_base
	return 0

# Ensure core_upgrades max levels reflect values from buyable core items
func _sync_core_max_levels_from_items():
	for core_item in core_items:
		var tk = _core_type_key(core_item.core_type)
		if core_upgrades.has(tk):
			core_upgrades[tk]["max_level"] = core_item.max_level

# Build dynamic core items list with labels and upgrade buttons
func _populate_core_items_ui():
	var container = $HFlowContainer/CoreUpgradesPanel/MarginContainer/VBoxContainer/CoreUpgradesContainer/VBoxContainer
	# Clear existing dynamic rows but keep static header/separators if any
	for child in container.get_children():
		if child is HBoxContainer:
			child.queue_free()

	for core_item in core_items:
		var item_node = SHOP_ITEM_CORE_SCENE.instantiate()
		var icon = item_node.get_node("Panel/MarginContainer/HBoxContainer/Icon")
		icon.texture = core_item.sprite
		var core_name_label = item_node.get_node("Panel/MarginContainer/HBoxContainer/VBox/NameLabel")
		core_name_label.text = core_item.name if core_item.name != "" else _core_type_key(core_item.core_type).capitalize()
		var btn = item_node.get_node("Panel/MarginContainer/HBoxContainer/VBox/UpgradeButton")
		var tk = _core_type_key(core_item.core_type)
		if tk == "unknown" or not core_upgrades.has(tk):
			continue
		btn.set_meta("type_key", tk)
		var lvl = core_upgrades[tk]["level"]
		var max_lvl = core_upgrades[tk]["max_level"]
		var stackable = core_item.is_stackable
		btn.text = _get_core_button_text(stackable, lvl, max_lvl)
		btn.pressed.connect(_on_dynamic_core_upgrade_pressed.bind(tk, core_item.name))
		core_name_label.tooltip_text = core_item.description + "\nPrice: " + str(core_item.price) + "[ kb ]"
		core_name_label.mouse_filter = Control.MOUSE_FILTER_STOP
		core_name_label.gui_input.connect(_on_core_item_label_clicked.bind(core_item))
		container.add_child(item_node)

func _on_dynamic_core_upgrade_pressed(type_key: String, display_name: String):
	var current_level = core_upgrades[type_key]["level"]
	var max_level = core_upgrades[type_key]["max_level"]
	if current_level < max_level:
		var upgrade_cost = _get_core_upgrade_cost(type_key)
		show_confirmation(
			"Upgrade " + display_name + " to level " + str(current_level + 1) + " for " + str(upgrade_cost) + " kb?",
			"upgrade_core",
			{"type": type_key}
		)
	else:
		Log.debug("Cannot upgrade: max level reached for ", type_key)

func _on_core_item_label_clicked(event: InputEvent, core_item: ItemDataCore):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_update_description_for_item(core_item)


# Update slot availability indicators based on current item and credits
func _update_slots_indicator_for_item(item: ItemData, from_inventory: bool):
	if item == null or not item is ItemDataWeapon:
		for slot in weapon_slots:
			slot.reset_indicator()
		return

	var weapon = item as ItemDataWeapon
	for slot in weapon_slots:
		var compatible = slot.can_accept_weapon(weapon)
		var enough = true
		if from_inventory:
			enough = _current_money >= weapon.price
		slot.set_indicator_by_flags(compatible, enough)


func _clear_slots_indicator():
	for slot in weapon_slots:
		slot.reset_indicator()


func _can_mount_item_in_slot(item: ItemData, slot_index: int) -> bool:
	if not item is ItemDataWeapon:
		return false

	var weapon = item as ItemDataWeapon
	var slot = weapon_slots[slot_index]
	# La compatibilità ora è gestita da can_accept_weapon che usa mount_points
	return slot.can_accept_weapon(weapon)




func _on_inventory_item_clicked(event: InputEvent, item: ItemData):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if selected_item == item:
			# Deseleziona se clicco lo stesso item
			selected_item = null
			_clear_slots_indicator()
			_set_default_description()
		else:
			# Seleziona il nuovo item
			selected_item = item
			_update_slots_indicator_for_item(item, true)
			_update_description_for_item(item)

func _on_weapon_slot_clicked(slot_index: int):
	# Update description when clicking on a weapon slot
	var weapon_data = equipped_weapons[slot_index]
	_update_description_for_item(weapon_data)


func _on_return_pressed():
	# Save data to player
	_save_data_to_player()
	
	# For now, just go back to main menu. Later this will save state and return to game
	emit_signal("shop_closed")
	if get_tree().get_current_scene() == self:
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")
	else:
		queue_free()


func _save_data_to_player():
	var player_node = get_tree().get_first_node_in_group("player")
	if not player_node:
		Log.debug("Player not found, cannot save shop data")
		return
	
	# Save equipped_weapons
	for i in range(SLOT_COUNT):
		var weapon_data = {
			"weapon": equipped_weapons[i],
			"fire_rate_level": weapon_upgrades[i]["fire_rate_level"],
			"damage_level": weapon_upgrades[i]["damage_level"],
			"energy_used": weapon_upgrades[i]["energy_used"]
		}
		player_node.set_equipped_weapon(i, weapon_data)
	
	# Save core_upgrades
	var key_mapping = {
		"speed": "speed",
		"shield": "shield",
		"shield_regen": "shield_regen",		
		"map": "map",
		"acceleration": "acceleration",
		"turn_speed": "turn_speed"
	}

	
	for key in core_upgrades.keys():
		var player_key = key_mapping.get(key, key)
		var value = core_upgrades[key]["level"]
		# Usa is_stackable per decidere se boolean o numerico
		var is_stackable = true
		for core_item in core_items:
			if _core_type_key(core_item.core_type) == key:
				is_stackable = core_item.is_stackable
				break
		if is_stackable:
			player_node.set_core_upgrade(player_key, value)
		else:
			player_node.set_core_upgrade(player_key, value > 0)
