extends Control

# Shop system for purchasing weapons, upgrades, and utilities

const SLOT_COUNT = 4
const DRAG_PREVIEW_SIZE = Vector2(64, 64)
const SHOP_ITEM_SCENE = preload("res://scenes/ui/shop_item.tscn")
const SHOP_ITEM_CORE_SCENE = preload("res://scenes/ui/shop_item_core.tscn")

# Constants for Dictionary keys to avoid typos and improve maintainability
const KEY_FIRE_RATE_LEVEL = "fire_rate_level"
const KEY_DAMAGE_LEVEL = "damage_level"
const KEY_ENERGY_USED = "energy_used"
const KEY_LEVEL = "level"
const KEY_MAX_LEVEL = "max_level"
const UPGRADE_ENERGY_COST = 2
const SELL_PRICE_MULTIPLIER = 0.5

# Shop data
var available_items: Array[ItemData] = []
var equipped_weapons: Array = []  # Will hold weapon data for each slot
var inventory_items: Array[ItemData] = []  # All items loaded (legacy)
var weapon_items: Array[ItemDataWeapon] = []  # Buyable weapons for right panel
var core_items: Array[ItemDataCore] = []  # Core upgrades for left panel
var weapon_upgrades: Array = []  # Will hold upgrade data for each slot: {"fire_rate_level": int, "damage_level": int, "energy_used": int}
var max_energy_per_weapon: int = 10  # Maximum energy capacity per weapon
var core_upgrades: Dictionary = {
	ItemDataCore.CoreType.SPEED: {"level": 0},
	ItemDataCore.CoreType.SHIELD: {"level": 0},
	ItemDataCore.CoreType.SHIELD_REGEN: {"level": 0},
	ItemDataCore.CoreType.MAP: {"level": 0},  # Map is one-time purchase
	ItemDataCore.CoreType.ACCELERATION: {"level": 0},
	ItemDataCore.CoreType.TURN_SPEED: {"level": 0}
}

var player: CharacterBody2D  
var _current_money: int = 1000  # Monete interne al shop
var _is_exiting: bool = false
var current_level_index: int = 0
var price_growth_per_level: float = ProjectSettings.get_setting("custom/general/weapon_price_growth", 0.12)

# Metodo per impostare le monete iniziali
func set_money(amount: int):
	_current_money = amount
	update_credits_display()

func set_level_index(index: int):
	current_level_index = max(index, 0)
	price_growth_per_level = ProjectSettings.get_setting("custom/general/weapon_price_growth", 0.12)
	_refresh_price_sensitive_ui()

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
@onready var credits_label = $HFlowContainer/RightVBox/CreditsPanel/CreditsLabel
@onready var return_button = $HFlowContainer/RightVBox/ReturnButton
@onready var confirmation_dialog = $ConfirmationDialog
@onready var description_label = $HFlowContainer/RightVBox/DescriptionPanel/MarginContainer/VBoxContainer/ScrollContainer/DescriptionLabel
@onready var name_label = $HFlowContainer/RightVBox/DescriptionPanel/MarginContainer/VBoxContainer/Header/Label


# Drag and drop state
var dragged_item: ItemData = null
var dragged_from_inventory: bool = false
var dragged_slot_index: int = -1
var selected_item: ItemData = null
signal shop_closed
var _typing_session_id: int = 0
var _typing_char_delay: float = 0.008  # seconds per character; tweak for "old PC" feel
var _cursor_blink_timer: Timer
var _is_cursor_visible: bool = false

# Helper methods for upgrade data access
func _init_weapon_upgrade_data() -> Dictionary:
	return {
		KEY_FIRE_RATE_LEVEL: 0,
		KEY_DAMAGE_LEVEL: 0,
		KEY_ENERGY_USED: 0
	}
func _get_weapon_upgrade_level(slot_index: int, upgrade_type: String) -> int:
	return weapon_upgrades[slot_index].get(upgrade_type + "_level", 0)
func _get_core_upgrade_level(type: ItemDataCore.CoreType) -> int:
	return core_upgrades.get(type, {}).get(KEY_LEVEL, 0)
func _is_core_stackable(type: ItemDataCore.CoreType) -> bool:
	for core_item in core_items:
		if core_item.core_type == type:
			return core_item.is_stackable
	return false
func _get_core_item(type: ItemDataCore.CoreType) -> ItemDataCore:
	for core_item in core_items:
		if core_item.core_type == type:
			return core_item
	return null

func _ready():
	# Initialize arrays
	equipped_weapons.resize(SLOT_COUNT)
	equipped_weapons.fill(null)
	weapon_upgrades.resize(SLOT_COUNT)
	for i in range(SLOT_COUNT):
		weapon_upgrades[i] = _init_weapon_upgrade_data()

	# Set spaceship visual properties to match the player
	load_available_items()
	# Initialize cursor blink timer before setup_ui
	_cursor_blink_timer = Timer.new()
	_cursor_blink_timer.wait_time = 0.5  # Blink every 0.5 seconds
	_cursor_blink_timer.autostart = false
	_cursor_blink_timer.timeout.connect(_on_cursor_blink)
	add_child(_cursor_blink_timer)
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

	# Allow keyboard Return/Escape to exit immediately (unhandled input) when no modal is visible
	set_process_unhandled_input(true)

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
			KEY_FIRE_RATE_LEVEL: player_weapons[i][KEY_FIRE_RATE_LEVEL],
			KEY_DAMAGE_LEVEL: player_weapons[i][KEY_DAMAGE_LEVEL],
			KEY_ENERGY_USED: player_weapons[i][KEY_ENERGY_USED]
		}
	
	# Load core_upgrades
	var player_upgrades = player_node.get_core_upgrades()
	for key in player_upgrades.keys():
		if core_upgrades.has(key):
			var value = player_upgrades[key]
			var is_stackable = _is_core_stackable(key)
			core_upgrades[key][KEY_LEVEL] = int(value) if is_stackable else (1 if value else 0)
	
	# Update UI after loading
	update_credits_display()
	update_core_display()
	for i in range(SLOT_COUNT):
		update_slot_display(i)

func load_available_items():
	# Load all item resources from res://scenes/items/buyable/
	# Support both editor filenames ("*.tres") and exported names
	# (e.g. "wp_normal_shot.tres.remap" or "wp_normal_shot.tres.import").
	var path = "res://scenes/items/buyable/"
	var dir = DirAccess.open(path)
	if not dir:
		Log.error("Buyable items folder not found:", path)
		return

	# Clear previous lists to avoid duplicates on reload
	available_items.clear()
	inventory_items.clear()
	weapon_items.clear()
	core_items.clear()

	dir.list_dir_begin()
	var file_name = dir.get_next()
	var found_files: Array = []
	while file_name != "":
		# skip directories
		if not dir.current_is_dir():
			# match any filename that contains the .tres marker (covers .tres, .tres.remap, .tres.import)
			if file_name.find(".tres") != -1:
				# remove exporter suffixes like .import or .remap
				var clean_name = file_name.replace(".import", "").replace(".remap", "")
				if not found_files.has(clean_name):
					found_files.append(clean_name)
		file_name = dir.get_next()
	dir.list_dir_end()

	# Sort alphabetically by filename and load
	found_files.sort()
	for fn in found_files:
		var resource_path = path + fn
		var item = load(resource_path) as ItemData
		if item:
			available_items.append(item)
			inventory_items.append(item)
			# Classify into weapons vs core
			if item.category == ItemData.Category.WEAPON and item is ItemDataWeapon:
				weapon_items.append(item as ItemDataWeapon)
			elif item.category == ItemData.Category.CORE and item is ItemDataCore:
				core_items.append(item as ItemDataCore)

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


func _get_price_multiplier() -> float:
	var multiplier = 1.0 + (current_level_index * price_growth_per_level)
	return max(1.0, multiplier)


func _scale_price(base_price: int) -> int:
	return int(ceil(base_price * _get_price_multiplier()))


func _get_item_price(item: ItemData) -> int:
	if not item:
		return 0
	return _scale_price(item.price)


func _refresh_price_sensitive_ui() -> void:
	update_core_display()
	if selected_item:
		_update_description_for_item(selected_item)
		_update_slots_indicator_for_item(selected_item, true)


func _set_default_description():
	# Cancel any ongoing typing and type the default description
	_typing_session_id += 1
	name_label.text = "DESCRIPTION"
	_start_typing_description("Select an item to see description...")


func _update_description_for_item(item: ItemData):
	if item == null:
		_set_default_description()
		return
	var text := ""
	
	name_label.text = item.name

	# Dynamically extract properties
	var excluded_props = ["category", "sprite", "name", "bullet_scene", "shoot_sound", "bullet_sprite"]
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

	# Type the description slowly (typewriter effect)
	_start_typing_description(text)


func _start_typing_description(text: String) -> void:
	# Increment session id to cancel any previous typing
	_typing_session_id += 1
	var session := _typing_session_id
	# Clear immediately, then type
	description_label.text = ""
	# Start cursor blinking
	_cursor_blink_timer.start()
	_is_cursor_visible = true
	_update_cursor_display()
	# Run the typing coroutine (awaits inside will yield)
	_type_description(text, session)


func _type_description(text: String, session: int) -> void:
	# Type text char-by-char; aborted if session no longer current
	var delay = _typing_char_delay
	for i in range(text.length()):
		if session != _typing_session_id:
			return
		description_label.text = text.substr(0, i + 1)
		_update_cursor_display()
		# Slightly longer pause on newlines for readability
		if text[i] == "\n":
			await get_tree().create_timer(delay * 6).timeout
		else:
			await get_tree().create_timer(delay).timeout
	# Typing complete, stop cursor
	_cursor_blink_timer.stop()
	description_label.text = text  # Ensure full text without cursor


func _format_property_name(prop_name: String) -> String:
	var formatted = prop_name.replace("_", " ")
	if formatted.length() > 0:
		formatted = formatted[0].to_upper() + formatted.substr(1)
	return formatted
func _map_enum_value(item: ItemData, prop: String, value: int) -> String:
	if not item is ItemDataWeapon:
		return str(value)
	if prop == "mount_points":
		var m_enum = ItemDataWeapon.Mount
		for enum_key in m_enum:
			if m_enum[enum_key] == value:
				return enum_key.capitalize()
	elif prop == "fire_relative_direction":
		var d_enum = ItemDataWeapon.Direction
		for enum_key in d_enum:
			if d_enum[enum_key] == value:
				return enum_key.capitalize()
	return str(value)
func _format_array_element(elem, item: ItemData, prop: String) -> String:
	if elem == null:
		return ""
	match typeof(elem):
		TYPE_STRING:
			return str(elem)
		TYPE_INT:
			return _map_enum_value(item, prop, elem)
		TYPE_OBJECT:
			if elem is Resource:
				return elem.resource_path.get_file() if elem.resource_path != "" else elem.get_class()
			return str(elem)
		_:
			return str(elem)
func _join_array_items(items: Array, max_items: int = 8) -> String:
	if items.size() == 0:
		return ""
	var count = min(items.size(), max_items)
	var result := ""
	for i in range(count):
		result += str(items[i])
		if i < count - 1:
			result += ", "
	return result + (" …" if items.size() > max_items else "")
func _is_control_or_descendant(parent: Control, child: Control) -> bool:
	return parent == child or (child and parent.is_ancestor_of(child))


func _add_property_to_text(text: String, prop: String, item: ItemData) -> String:
	var value = item.get(prop)
	if prop == "price":
		value = _scale_price(int(value))
	if prop == "upgrade_cost_base":
		value = _scale_price(int(value))
	
	# Boolean: only show when true
	if typeof(value) == TYPE_BOOL:
		if value:
			text += "• " + _format_property_name(prop) + "\n"
		return text

	# Array: format as comma-separated list
	if typeof(value) == TYPE_ARRAY:
		var items: Array = []
		for elem in value:
			var formatted = _format_array_element(elem, item, prop)
			if formatted != "":
				items.append(formatted)
		
		if items.size() > 0:
			text += "• " + _format_property_name(prop) + ": " + _join_array_items(items) + "\n"
		return text

	# Other types: show name: value if valid
	if value != null and str(value) != "" and str(value) != "<null>":
		text += "• " + _format_property_name(prop) + ": " + str(value) + "\n"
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
		var preview = inventory_node.duplicate()
		preview.set_meta("item", null)
		preview.set_meta("inventory_index", -1)
		preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_drag_preview(preview)
		_update_slots_indicator_for_item(dragged_item, true)
		return {"item": dragged_item, "from_inventory": true}

	# Check if dragging from weapon slot
	for i in range(weapon_slots.size()):
		var slot = weapon_slots[i]
		if _is_control_or_descendant(slot, dragged_control):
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
		if _is_control_or_descendant(slot, hovered):
			if dragged_item and not _can_mount_item_in_slot(dragged_item, weapon_slots.find(slot)):
				return false
			return true
	if _is_control_or_descendant(inventory_container, hovered) or _is_control_or_descendant(self, hovered):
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
					"Buy " + item.name + " for " + str(_get_item_price(item)) + " kb?",
					"buy_to_slot",
					{"slot_index": drop_slot_index, "item": item}
				)
			else:
				show_confirmation(
					"Replace weapon with " + item.name + " for " + str(_get_item_price(item)) + " kb?",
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


func _on_confirmation_canceled():
	reset_drag_state()


func buy_item_to_slot(slot_index: int, item: ItemData):
	var buy_price = _get_item_price(item)
	if _current_money >= buy_price:
		_current_money -= buy_price
		equipped_weapons[slot_index] = item
		weapon_upgrades[slot_index] = _init_weapon_upgrade_data()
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
	weapon_upgrades[slot_index] = _init_weapon_upgrade_data()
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
	var base_price = _scale_price(weapon_data.price)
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

		for level in range(1, upgrades[KEY_FIRE_RATE_LEVEL] + 1):
			fire_rate_cost += _scale_price(weapon_data.upgrade_cost_base * level)

		for level in range(1, upgrades[KEY_DAMAGE_LEVEL] + 1):
			damage_cost += _scale_price(weapon_data.upgrade_cost_base * level)

		upgrade_value = (fire_rate_cost + damage_cost) * SELL_PRICE_MULTIPLIER

	return int((base_price + upgrade_value) * SELL_PRICE_MULTIPLIER)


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
	var current_level = _get_weapon_upgrade_level(slot_index, upgrade_type)
	return _scale_price(weapon.upgrade_cost_base * (current_level + 1))


func _can_upgrade_weapon(slot_index: int, upgrade_type: String) -> bool:
	if equipped_weapons[slot_index] == null:
		Log.debug("ERROR: No weapon in slot:", slot_index)
		return false
	
	var weapon = equipped_weapons[slot_index] as ItemDataWeapon
	var current_level = _get_weapon_upgrade_level(slot_index, upgrade_type)
	var current_energy = weapon_upgrades[slot_index][KEY_ENERGY_USED]
	
	if current_level >= weapon.max_upgrade_levels or current_energy >= max_energy_per_weapon:
		Log.debug("Cannot upgrade: max level reached or insufficient energy capacity")
		return false
	
	var upgrade_cost = _calculate_upgrade_cost(slot_index, upgrade_type)
	show_confirmation(
		"Upgrade " + upgrade_type.replace("_", " ").capitalize() + " to level " + str(current_level + 1) + " for " + str(upgrade_cost) + " kb?\nEnergy cost: " + str(UPGRADE_ENERGY_COST),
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
		weapon_upgrades[slot_index][KEY_ENERGY_USED] += UPGRADE_ENERGY_COST
		update_credits_display()
		update_slot_display(slot_index)
		Log.debug("Upgraded " + upgrade_type + " for slot ", slot_index, " to level ", _get_weapon_upgrade_level(slot_index, upgrade_type))
	else:
		Log.debug("Not enough credits for upgrade!")


func reset_drag_state():
	dragged_item = null
	dragged_from_inventory = false
	dragged_slot_index = -1
	_clear_slots_indicator()


func _on_upgrade_fire_rate(slot_index: int):
	_can_upgrade_weapon(slot_index, "fire_rate")
func _on_upgrade_damage(slot_index: int):
	_can_upgrade_weapon(slot_index, "damage")


func upgrade_core(type: ItemDataCore.CoreType):
	var upgrade_cost = _get_core_upgrade_cost(type)

	if _current_money >= upgrade_cost:
		_current_money -= upgrade_cost
		core_upgrades[type][KEY_LEVEL] += 1
		update_credits_display()
		update_core_display()
		Log.debug("Upgraded ", type, " to level ", _get_core_upgrade_level(type))
	else:
		Log.debug("Not enough credits for ", type, " upgrade!")


func update_core_display():
	var core_container = $HFlowContainer/CoreUpgradesPanel/MarginContainer/VBoxContainer/CoreUpgradesContainer/VBoxContainer
	for item_node in core_container.get_children():
		if not item_node.has_method("set_data"):
			continue
		var tk = item_node.core_type
		if not core_upgrades.has(tk):
			continue
		var core_item_data = _get_core_item(tk)
		if core_item_data:
			var display_name = core_item_data.name if core_item_data.name != "" else str(tk).replace("CoreType.", "").capitalize()
			item_node.set_data(tk, display_name, _is_core_stackable(tk), _get_core_upgrade_level(tk), core_upgrades[tk][KEY_MAX_LEVEL], _scale_price(core_item_data.price), core_item_data.description, core_item_data.sprite, core_item_data)



func _get_core_upgrade_cost(type_key: ItemDataCore.CoreType) -> int:
	var core_item = _get_core_item(type_key)
	return _scale_price(core_item.price) if core_item else 0
func _sync_core_max_levels_from_items():
	for core_item in core_items:
		var tk = core_item.core_type
		if core_upgrades.has(tk):
			core_upgrades[tk][KEY_MAX_LEVEL] = core_item.max_level

func _populate_core_items_ui():
	var container = $HFlowContainer/CoreUpgradesPanel/MarginContainer/VBoxContainer/CoreUpgradesContainer/VBoxContainer
	for child in container.get_children():
		if child is HBoxContainer:
			child.queue_free()
	for core_item in core_items:
		if not core_upgrades.has(core_item.core_type):
			continue
		var item_node = SHOP_ITEM_CORE_SCENE.instantiate()
		container.add_child(item_node)
		var tk = core_item.core_type
		var display_name = core_item.name if core_item.name != "" else str(tk).replace("CoreType.", "").capitalize()
		item_node.set_data(tk, display_name, core_item.is_stackable, core_upgrades[tk][KEY_LEVEL], core_upgrades[tk][KEY_MAX_LEVEL], _scale_price(core_item.price), core_item.description, core_item.sprite, core_item)
		item_node.upgrade_requested.connect(_on_dynamic_core_upgrade_pressed)
		item_node.label_clicked.connect(_on_core_item_label_clicked)

func _on_cursor_blink():
	_is_cursor_visible = !_is_cursor_visible
	_update_cursor_display()
func _update_cursor_display():
	if _cursor_blink_timer and _cursor_blink_timer.is_stopped():
		return
	var base_text = description_label.text.trim_suffix("_").trim_suffix("|")
	description_label.text = (base_text + "|") if _is_cursor_visible else base_text
func _on_dynamic_core_upgrade_pressed(type_key: ItemDataCore.CoreType, _display_name: String):
	upgrade_core(type_key)

func _on_core_item_label_clicked(event: InputEvent, core_item: ItemDataCore):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		Log.debug("Core item clicked:", core_item.name)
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
			enough = _current_money >= _get_item_price(weapon)
		slot.set_indicator_by_flags(compatible, enough)


func _clear_slots_indicator():
	for slot in weapon_slots:
		slot.reset_indicator()


func _can_mount_item_in_slot(item: ItemData, slot_index: int) -> bool:
	return item is ItemDataWeapon and weapon_slots[slot_index].can_accept_weapon(item)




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
	if _is_exiting:
		return
	_is_exiting = true
	set_process_unhandled_input(false)
	queue_free()  # Remove the shop immediately to prevent multiple triggers
	# Save data to player
	_save_data_to_player()
	
	emit_signal("shop_closed")


func _unhandled_input(event):
	# If a modal confirmation dialog is open let it handle accept/cancel first
	if confirmation_dialog and confirmation_dialog.is_visible():
		return
	if event.is_action_pressed("ui_cancel") or event.is_action_pressed("ui_accept"):
		_on_return_pressed()


func _save_data_to_player():
	var player_node = get_tree().get_first_node_in_group("player")
	if not player_node:
		Log.debug("Player not found, cannot save shop data")
		return
	
	# Save equipped_weapons
	for i in range(SLOT_COUNT):
		var weapon_data = {
			"weapon": equipped_weapons[i],
			KEY_FIRE_RATE_LEVEL: weapon_upgrades[i][KEY_FIRE_RATE_LEVEL],
			KEY_DAMAGE_LEVEL: weapon_upgrades[i][KEY_DAMAGE_LEVEL],
			KEY_ENERGY_USED: weapon_upgrades[i][KEY_ENERGY_USED]
		}
		Log.debug("[SHOP SAVE] Slot %d: weapon=%s, fire_rate_level=%d, damage_level=%d, energy_used=%d" % [
			i, equipped_weapons[i], weapon_upgrades[i][KEY_FIRE_RATE_LEVEL], weapon_upgrades[i][KEY_DAMAGE_LEVEL], weapon_upgrades[i][KEY_ENERGY_USED]
		])
		player_node.set_equipped_weapon(i, weapon_data)
	
	# Save core_upgrades
	for key in core_upgrades.keys():
		var value = _get_core_upgrade_level(key)
		var is_stackable = _is_core_stackable(key)
		var save_value
		if is_stackable:
			save_value = value
		else:
			save_value = value > 0
		Log.debug("Saving core upgrade (%s): %s level: %s" % ["stackable" if is_stackable else "non-stackable", key, value])
		player_node.set_core_upgrade(key, save_value)
