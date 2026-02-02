extends Control

# UI Controller per la Test Arena

var test_arena: Node2D
var current_slot: int = 0
var available_weapons: Array[String] = []

@onready var slot_buttons = [
	$MarginContainer/VBoxContainer/SlotHBox/Slot0,
	$MarginContainer/VBoxContainer/SlotHBox/Slot1,
	$MarginContainer/VBoxContainer/SlotHBox/Slot2,
	$MarginContainer/VBoxContainer/SlotHBox/Slot3
]

@onready var weapon_selector = $MarginContainer/VBoxContainer/WeaponSelector
@onready var equip_button = $MarginContainer/VBoxContainer/EquipButton
@onready var remove_button = $MarginContainer/VBoxContainer/RemoveButton

@onready var fire_rate_label = $MarginContainer/VBoxContainer/FireRateLabel
@onready var fire_rate_slider = $MarginContainer/VBoxContainer/FireRateHBox/FireRateSlider
@onready var fire_rate_btn = $MarginContainer/VBoxContainer/FireRateHBox/FireRateBtn

@onready var damage_label = $MarginContainer/VBoxContainer/DamageLabel
@onready var damage_slider = $MarginContainer/VBoxContainer/DamageHBox/DamageSlider
@onready var damage_btn = $MarginContainer/VBoxContainer/DamageHBox/DamageBtn

@onready var spawn_enemy_btn = $MarginContainer/VBoxContainer/SpawnEnemyBtn
@onready var clear_enemies_btn = $MarginContainer/VBoxContainer/ClearEnemiesBtn
@onready var respawn_btn = $MarginContainer/VBoxContainer/RespawnBtn


func _init():
	print("TEST ARENA UI - SCRIPT LOADED")


func _ready():
	print("TEST ARENA UI - _ready() CALLED")
	test_arena = get_parent().get_parent()  # PanelDebug -> DebugUI -> TestArena
	print("TEST ARENA UI - get_parent done: ", test_arena)
	
	# Wait one frame for @onready variables to be initialized
	await get_tree().process_frame
	
	print("TEST ARENA UI - checking player")
	# Ensure player exists
	if not test_arena.player:
		Log.error("Player not found in test_arena!")
		return
	
	print("TEST ARENA UI - initializing")
	Log.info("Test Arena UI initializing...")
	
	# Verify all nodes exist
	if not equip_button:
		Log.error("equip_button is null!")
		return
	if not spawn_enemy_btn:
		Log.error("spawn_enemy_btn is null!")
		return
	
	Log.info("All UI nodes found successfully")
	
	# Setup slot buttons
	for i in range(slot_buttons.size()):
		if not slot_buttons[i]:
			Log.error("Slot button %d is null!" % i)
			continue
		slot_buttons[i].pressed.connect(_on_slot_selected.bind(i))
		slot_buttons[i].modulate = Color.GRAY
	
	slot_buttons[0].modulate = Color.WHITE
	
	# Setup weapon selector
	weapon_selector.item_selected.connect(_on_weapon_selected)
	
	# Setup equip/remove buttons
	equip_button.pressed.connect(_on_equip_pressed)
	remove_button.pressed.connect(_on_remove_pressed)
	Log.info("Equip buttons connected")
	
	# Setup upgrade sliders
	fire_rate_slider.value_changed.connect(_on_fire_rate_changed)
	fire_rate_btn.pressed.connect(_on_fire_rate_set)
	
	damage_slider.value_changed.connect(_on_damage_changed)
	damage_btn.pressed.connect(_on_damage_set)
	
	# Setup enemy buttons
	spawn_enemy_btn.pressed.connect(test_arena.spawn_enemies.bind(1))
	clear_enemies_btn.pressed.connect(test_arena.clear_enemies)
	respawn_btn.pressed.connect(test_arena.respawn_enemies)
	Log.info("Enemy buttons connected")
	
	Log.info("Test Arena UI signals connected")
	
	# Initialize weapon dropdown (will be populated by test_arena via setup_weapons)
	update_display()


func setup_weapons(weapons: Array[String]):
	"""Setup the weapon dropdown"""
	available_weapons = weapons
	weapon_selector.clear()
	for i in range(available_weapons.size()):
		var weapon_path = available_weapons[i]
		var weapon = load(weapon_path) as ItemDataWeapon
		if weapon:
			weapon_selector.add_item(weapon.name, i)


func _on_slot_selected(slot: int):
	"""Seleziona uno slot"""
	current_slot = slot
	
	# Update button colors
	for i in range(slot_buttons.size()):
		if i == current_slot:
			slot_buttons[i].modulate = Color.WHITE
		else:
			slot_buttons[i].modulate = Color.GRAY
	
	update_display()


func _on_weapon_selected(_index: int):
	"""Selezione arma dal dropdown"""
	pass


func _on_equip_pressed():
	"""Equipaggia l'arma selezionata nello slot corrente"""
	var selected_idx = weapon_selector.get_selected_id()
	if selected_idx < 0 or selected_idx >= available_weapons.size():
		Log.error("Invalid weapon selection")
		return
	
	var weapon_path = available_weapons[selected_idx]
	var fire_rate_lvl = int(fire_rate_slider.value)
	var damage_lvl = int(damage_slider.value)
	
	test_arena.equip_weapon_to_slot(current_slot, weapon_path, fire_rate_lvl, damage_lvl)
	update_display()


func _on_remove_pressed():
	"""Rimuove l'arma dallo slot corrente"""
	test_arena.remove_weapon_from_slot(current_slot)
	fire_rate_slider.value = 0
	damage_slider.value = 0
	update_display()


func _on_fire_rate_changed(value: float):
	"""Aggiorna il label del fire rate"""
	fire_rate_label.text = "Fire Rate Level: %d" % int(value)


func _on_fire_rate_set():
	"""Applica il livello di fire rate"""
	if not test_arena or not test_arena.player:
		return
	
	var fire_rate_lvl = int(fire_rate_slider.value)
	var weapon_data = test_arena.player.get_equipped_weapon(current_slot)
	if not weapon_data or not weapon_data.get("weapon"):
		Log.error("No weapon equipped in slot %d" % current_slot)
		return
	
	weapon_data["fire_rate_level"] = fire_rate_lvl
	test_arena.player.set_equipped_weapon(current_slot, weapon_data)
	Log.debug("Set fire rate level to %d for slot %d" % [fire_rate_lvl, current_slot])


func _on_damage_changed(value: float):
	"""Aggiorna il label del danno"""
	damage_label.text = "Damage Level: %d" % int(value)


func _on_damage_set():
	"""Applica il livello di danno"""
	if not test_arena or not test_arena.player:
		return
	
	var damage_lvl = int(damage_slider.value)
	var weapon_data = test_arena.player.get_equipped_weapon(current_slot)
	if not weapon_data or not weapon_data.get("weapon"):
		Log.error("No weapon equipped in slot %d" % current_slot)
		return
	
	weapon_data["damage_level"] = damage_lvl
	test_arena.player.set_equipped_weapon(current_slot, weapon_data)
	Log.debug("Set damage level to %d for slot %d" % [damage_lvl, current_slot])


func update_display():
	"""Aggiorna i valori visualizzati"""
	if not test_arena or not test_arena.player:
		return
	
	var weapon_data = test_arena.player.get_equipped_weapon(current_slot)
	
	if weapon_data and weapon_data.get("weapon"):
		var weapon = weapon_data["weapon"] as ItemDataWeapon
		fire_rate_slider.value = weapon_data.get("fire_rate_level", 0)
		damage_slider.value = weapon_data.get("damage_level", 0)
		fire_rate_label.text = "Fire Rate Level: %d" % weapon_data.get("fire_rate_level", 0)
		damage_label.text = "Damage Level: %d" % weapon_data.get("damage_level", 0)
	else:
		fire_rate_slider.value = 0
		damage_slider.value = 0
		fire_rate_label.text = "Fire Rate Level: 0"
		damage_label.text = "Damage Level: 0"
