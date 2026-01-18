extends Panel

# Weapon slot for shop UI - represents a mount point on the spaceship

signal upgrade_fire_rate_requested(slot_index: int)
signal upgrade_damage_requested(slot_index: int)
signal weapon_equipped(weapon_data: ItemDataWeapon, slot_index: int)
signal weapon_removed(slot_index: int)
signal slot_clicked(weapon_data: ItemDataWeapon, slot_index: int)

@export var mount_point: ItemDataWeapon.Mount = ItemDataWeapon.Mount.FRONT
@export var slot_index: int = 0

var equipped_weapon: ItemDataWeapon = null
var upgrade_data: Dictionary = {"fire_rate_level": 0, "damage_level": 0, "energy_used": 0}

# Availability indicator states
enum AvailabilityStatus { NONE, COMPATIBLE_ENOUGH, COMPATIBLE_NO_FUNDS, INCOMPATIBLE }

@onready var availability_indicator: ColorRect = $AvailabilityIndicator
@onready var weapon_icon: TextureRect = $WeaponIcon
@onready var fire_rate_button: Button = $FireRateButton
@onready var damage_button: Button = $DamageButton


func _ready():
	# Connect button signals
	fire_rate_button.pressed.connect(_on_fire_rate_button_pressed)
	damage_button.pressed.connect(_on_damage_button_pressed)

	# Setup drag and drop
	mouse_filter = Control.MOUSE_FILTER_PASS
	
	# Connect click detection
	gui_input.connect(_on_slot_gui_input)

	# Ensure the indicator material is unique per slot (avoid shared params)
	if availability_indicator.material:
		availability_indicator.material = availability_indicator.material.duplicate()


func set_weapon(weapon: ItemDataWeapon):
	equipped_weapon = weapon
	if weapon:
		weapon_icon.texture = weapon.sprite
		weapon_icon.visible = true
		fire_rate_button.visible = true
		damage_button.visible = true
		weapon_equipped.emit(weapon, slot_index)
	else:
		clear_weapon()


func clear_weapon():
	equipped_weapon = null
	weapon_icon.texture = null
	weapon_icon.visible = false
	fire_rate_button.visible = false
	damage_button.visible = false
	upgrade_data = {"fire_rate_level": 0, "damage_level": 0, "energy_used": 0}
	weapon_removed.emit(slot_index)


func can_accept_weapon(weapon: ItemDataWeapon) -> bool:
	if not weapon:
		return false
	# Allow BOTH_SIDES weapons to fit LEFT or RIGHT slots
	if weapon.mount_point == ItemDataWeapon.Mount.BOTH_SIDES:
		return mount_point == ItemDataWeapon.Mount.LEFT or mount_point == ItemDataWeapon.Mount.RIGHT
	return weapon.mount_point == mount_point


func _set_led_color(c: Color):
	var mat := availability_indicator.material
	if mat and mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("led_color", c)
	else:
		availability_indicator.color = c


func set_indicator_status(status: int):
	match status:
		AvailabilityStatus.COMPATIBLE_ENOUGH:
			_set_led_color(Color(0.2, 0.8, 0.2, 1.0))  # Verde
		AvailabilityStatus.COMPATIBLE_NO_FUNDS:
			_set_led_color(Color(0.95, 0.85, 0.2, 1.0))  # Giallo
		AvailabilityStatus.INCOMPATIBLE:
			_set_led_color(Color(0.9, 0.25, 0.25, 1.0))  # Rosso
		_:
			_set_led_color(Color(0.2, 0.2, 0.2, 1.0))  # Grigio (default)


func set_indicator_by_flags(compatible: bool, enough_credits: bool):
	if compatible:
		if enough_credits:
			set_indicator_status(AvailabilityStatus.COMPATIBLE_ENOUGH)
		else:
			set_indicator_status(AvailabilityStatus.COMPATIBLE_NO_FUNDS)
	else:
		set_indicator_status(AvailabilityStatus.INCOMPATIBLE)


func reset_indicator():
	set_indicator_status(AvailabilityStatus.NONE)


func get_weapon() -> ItemDataWeapon:
	return equipped_weapon


func _on_fire_rate_button_pressed():
	upgrade_fire_rate_requested.emit(slot_index)


func _on_damage_button_pressed():
	upgrade_damage_requested.emit(slot_index)

func _on_slot_gui_input(event: InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if equipped_weapon:
			slot_clicked.emit(equipped_weapon, slot_index)


# Drag and drop support
func _get_drag_data(at_position: Vector2) -> Variant:
	if not equipped_weapon:
		return null

	# Create preview
	var preview = TextureRect.new()
	preview.texture = equipped_weapon.sprite
	preview.custom_minimum_size = Vector2(64, 64)
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.modulate = Color(1, 1, 1, 0.7)
	set_drag_preview(preview)

	return {"weapon": equipped_weapon, "from_slot": slot_index}


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not data is Dictionary:
		return false

	if "weapon" in data:
		var weapon = data["weapon"] as ItemDataWeapon
		return can_accept_weapon(weapon)

	return false


func _drop_data(at_position: Vector2, data: Variant):
	if not data is Dictionary or not "weapon" in data:
		return

	var weapon = data["weapon"] as ItemDataWeapon
	if not can_accept_weapon(weapon):
		return

	set_weapon(weapon)
