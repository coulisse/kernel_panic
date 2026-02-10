class_name UIManager

var hud_node: CanvasLayer
var hud_scene = preload("res://scenes/ui/hud.tscn")
var loading_layer: CanvasLayer

# Callbacks
var add_child_callback: Callable
var get_viewport_callback: Callable
var create_tween_callback: Callable

func set_add_child_callback(callback: Callable):
	add_child_callback = callback

func set_get_viewport_callback(callback: Callable):
	get_viewport_callback = callback

func set_create_tween_callback(callback: Callable):
	create_tween_callback = callback

func set_loading_layer(layer: CanvasLayer):
	loading_layer = layer


func create_ui():
	hud_node = hud_scene.instantiate()
	if add_child_callback:
		add_child_callback.call(hud_node)
	# Collega il mondo per la minimappa
	var svp_minimap = hud_node.find_child("SVPMinimap", true, false)
	if svp_minimap and get_viewport_callback:
		svp_minimap.world_2d = get_viewport_callback.call().world_2d


func update_ui(hp: float, shd: float, data_money: int):
	if hud_node:
		hud_node.update_health(hp)
		hud_node.update_shield(shd)
		hud_node.update_data_money(data_money)


func update_loading_bar(val: float):
	# Controlla che loading_layer sia ancora valido
	if not loading_layer or not is_instance_valid(loading_layer):
		Log.warn("update_loading_bar: loading_layer not valid")
		return
	var bar = loading_layer.get_node("VBoxContainer/LoadingBar")
	if bar:
		bar.value = val
		Log.debug("Loading bar updated to: %.0f%%" % val)


func play_transition_animation(level_name: String):
	var overlay = loading_layer.get_node("ColorRect")
	var label = loading_layer.get_node("VBoxContainer/LevelLabel")
	var bar = loading_layer.get_node("VBoxContainer/LoadingBar")

	label.text = level_name
	label.modulate.a = 0
	bar.value = 0
	bar.visible = true

	var tween = create_tween_callback.call().set_parallel(true)
	tween.tween_property(overlay, "color:a", 1.0, 0.4)
	tween.tween_property(label, "modulate:a", 1.0, 0.6)
	await tween.finished

	return loading_layer


func play_fade_in():
	var overlay = loading_layer.get_node("ColorRect")
	var label = loading_layer.get_node("VBoxContainer/LevelLabel")
	var bar = loading_layer.get_node("VBoxContainer/LoadingBar")

	var tween = create_tween_callback.call().set_parallel(true)
	tween.tween_property(overlay, "color:a", 0.0, 0.5)
	tween.tween_property(label, "modulate:a", 0.0, 0.3)
	tween.tween_property(bar, "modulate:a", 0.0, 0.3)
	await tween.finished

	bar.visible = false
	bar.modulate.a = 1.0


func update_level_number(level: int):
	if hud_node:
		hud_node.update_level_number(level)


func update_enemies_number(count: int):
	if hud_node:
		hud_node.update_enemies_number(count)


func update_gate_timer(time_left: float, is_visible: bool) -> void:
	if hud_node:
		hud_node.update_gate_timer(time_left, is_visible)
