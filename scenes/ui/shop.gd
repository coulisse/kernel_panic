extends Control

@onready
var sell_item_container = $MarginContainer/VBoxContainer/SellSection/ScrollContainer/SellItemContainer
@onready
var buy_item_container = $MarginContainer/VBoxContainer/BuySection/ScrollContainer/BuyItemContainer


func _ready() -> void:
	var ShopItemScene = load("res://scenes/ui/shop_item.tscn")
	
	# Create and add sell items (9 items)
	_populate_container(sell_item_container, ShopItemScene, 9)
	
	# Create and add buy items (9 items)
	_populate_container(buy_item_container, ShopItemScene, 9)


func _populate_container(container: Container, item_scene: PackedScene, count: int) -> void:
	for i in range(count):
		var item = item_scene.instantiate()
		item.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
		item.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
		container.add_child(item)


func _process(delta: float) -> void:
	pass
