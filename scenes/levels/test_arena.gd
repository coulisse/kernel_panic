extends Node2D

# Test Arena per il debug e testing delle armi

@export var enemy_type: String = "res://scenes/enemy/enemy_01.tscn"
@export var enemy_spawn_radius: float = 400.0
@export var initial_enemies: int = 3

@onready var player: CharacterBody2D = $Player
@onready var enemy_container: Node2D = $EnemyContainer

# Available weapons
var available_weapons: Array[String] = []

var enemy_scene: PackedScene


func _load_available_weapons():
	"""Carica tutte le armi disponibili dalla directory buyable"""
	var path = "res://scenes/items/buyable/"
	var dir = DirAccess.open(path)
	if not dir:
		Log.error("Cannot open buyable items directory: %s" % path)
		return
	
	var found_files = []
	dir.list_dir_begin()
	var file_name = dir.get_next()
	while file_name != "":
		if not dir.current_is_dir() and file_name.ends_with(".tres") and file_name.begins_with("wp_"):
			found_files.append(file_name)
		file_name = dir.get_next()
	dir.list_dir_end()
	
	found_files.sort()
	for fn in found_files:
		var resource_path = path + fn
		var item = load(resource_path) as ItemDataWeapon
		if item:
			available_weapons.append(resource_path)
	
	Log.info("Loaded %d weapons for test arena" % available_weapons.size())


func _ready():
	if not player:
		push_error("Player not found in test arena!")
		return
	
	# Setup camera to follow player
	var camera = Camera2D.new()
	camera.enabled = true
	player.add_child(camera)
	
	# Load available weapons from buyable directory
	_load_available_weapons()
	
	# Hide minimap indicator (not needed in test arena)
	var minimap_indicator = player.get_node_or_null("PlayerOnMiniMap")
	if minimap_indicator:
		minimap_indicator.visible = false
	
	enemy_scene = load(enemy_type)
	
	# Setup UI
	if has_node("DebugUI/PanelDebug"):
		var ui = $DebugUI/PanelDebug
		if ui.has_method("setup_weapons"):
			ui.setup_weapons(available_weapons)
	
	# Spawn initial enemies
	spawn_enemies(initial_enemies)
	
	# Log state
	Log.info("Test Arena started with %d enemies" % initial_enemies)


func _process(_delta):
	# ESC per tornare al menu
	if Input.is_action_just_pressed("ui_cancel"):
		get_tree().change_scene_to_file("res://scenes/ui/main_menu.tscn")


func spawn_enemies(count: int):
	"""Spawna nemici in cerchio attorno al player"""
	if not enemy_scene:
		Log.error("Enemy scene not found: %s" % enemy_type)
		return
	
	var angle_step = TAU / count
	for i in range(count):
		var angle = i * angle_step
		var spawn_pos = player.global_position + Vector2.from_angle(angle) * enemy_spawn_radius
		
		var enemy = enemy_scene.instantiate()
		enemy.global_position = spawn_pos
		var minimap = enemy.get_node_or_null("EnemyOnMiniMap")
		if minimap:
			minimap.visible = false
		enemy_container.add_child(enemy)
		Log.debug("Spawned enemy %d at %s" % [i, spawn_pos])
	
	Log.debug("Spawned %d enemies total" % count)


func clear_enemies():
	"""Rimuove tutti i nemici dalla scena"""
	for child in enemy_container.get_children():
		child.queue_free()
	Log.debug("Enemies cleared")


func equip_weapon_to_slot(slot: int, weapon_path: String, fire_rate_lvl: int = 0, damage_lvl: int = 0):
	"""Assegna un'arma a uno slot con livelli opzionali"""
	if slot < 0 or slot >= 4:
		Log.error("Invalid slot index: %d" % slot)
		return
	
	var weapon = load(weapon_path) as ItemDataWeapon
	if not weapon:
		Log.error("Failed to load weapon: %s" % weapon_path)
		return
	
	Log.info("Equipping weapon: %s to slot %d" % [weapon.name, slot])
	
	player.set_equipped_weapon(slot, {
		"weapon": weapon,
		"fire_rate_level": fire_rate_lvl,
		"damage_level": damage_lvl,
		"energy_used": 0
	})
	
	Log.info("Weapon equipped, calling mount_weapons()")
	player.mount_weapons()
	
	# Verify it was equipped
	var equipped = player.get_equipped_weapon(slot)
	Log.info("Verification - Slot %d now has: %s" % [slot, equipped.get("weapon")])
	
	Log.debug("Equipped %s to slot %d (FR:%d, DMG:%d)" % [weapon.name, slot, fire_rate_lvl, damage_lvl])


func remove_weapon_from_slot(slot: int):
	"""Rimuove l'arma da uno slot"""
	if slot < 0 or slot >= 4:
		Log.error("Invalid slot index: %d" % slot)
		return
	
	player.set_equipped_weapon(slot, {
		"weapon": null,
		"fire_rate_level": 0,
		"damage_level": 0,
		"energy_used": 0
	})
	player.mount_weapons()
	
	Log.debug("Removed weapon from slot %d" % slot)


func upgrade_weapon_fire_rate(slot: int, levels: int = 1):
	"""Aumenta il livello di fuoco di un'arma"""
	var weapon_data = player.get_equipped_weapon(slot)
	if not weapon_data or not weapon_data.get("weapon"):
		Log.error("No weapon equipped in slot %d" % slot)
		return
	
	weapon_data["fire_rate_level"] += levels
	player.set_equipped_weapon(slot, weapon_data)
	Log.debug("Upgraded fire rate for slot %d to level %d" % [slot, weapon_data["fire_rate_level"]])


func upgrade_weapon_damage(slot: int, levels: int = 1):
	"""Aumenta il livello di danno di un'arma"""
	var weapon_data = player.get_equipped_weapon(slot)
	if not weapon_data or not weapon_data.get("weapon"):
		Log.error("No weapon equipped in slot %d" % slot)
		return
	
	weapon_data["damage_level"] += levels
	player.set_equipped_weapon(slot, weapon_data)
	Log.debug("Upgraded damage for slot %d to level %d" % [slot, weapon_data["damage_level"]])


func reset_all_weapons():
	"""Resetta tutte le armi e gli upgrade"""
	for i in range(4):
		remove_weapon_from_slot(i)
	Log.debug("All weapons reset")


func respawn_enemies():
	"""Cancella e respawna i nemici"""
	clear_enemies()
	spawn_enemies(initial_enemies)
