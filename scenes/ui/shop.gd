extends Control

@onready
var sell_item_container = $MarginContainer/VBoxContainer/SellSection/ScrollContainer/SellItemContainer
@onready
var buy_item_container = $MarginContainer/VBoxContainer/BuySection/ScrollContainer/BuyItemContainer


# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	var ShopItemScene = load("res://scenes/ui/shop_item.tscn")
	var item_test1 = ShopItemScene.instantiate()
	var item_test2 = ShopItemScene.instantiate()
	var item_test3 = ShopItemScene.instantiate()
	var item_test4 = ShopItemScene.instantiate()
	var item_test5 = ShopItemScene.instantiate()
	var item_test6 = ShopItemScene.instantiate()
	var item_test7 = ShopItemScene.instantiate()
	var item_test8 = ShopItemScene.instantiate()
	var item_test9 = ShopItemScene.instantiate()

	item_test1.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test1.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test2.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test2.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test3.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test3.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test4.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test4.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test5.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test5.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test6.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test6.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test7.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test7.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test8.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test8.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test9.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test9.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"

	sell_item_container.add_child(item_test1)
	sell_item_container.add_child(item_test2)
	sell_item_container.add_child(item_test3)
	sell_item_container.add_child(item_test4)
	sell_item_container.add_child(item_test5)
	sell_item_container.add_child(item_test6)
	sell_item_container.add_child(item_test7)
	sell_item_container.add_child(item_test8)
	sell_item_container.add_child(item_test9)

	var item_test10 = ShopItemScene.instantiate()
	var item_test11 = ShopItemScene.instantiate()
	var item_test12 = ShopItemScene.instantiate()
	var item_test13 = ShopItemScene.instantiate()
	var item_test14 = ShopItemScene.instantiate()
	var item_test15 = ShopItemScene.instantiate()
	var item_test16 = ShopItemScene.instantiate()
	var item_test17 = ShopItemScene.instantiate()
	var item_test18 = ShopItemScene.instantiate()

	item_test10.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test10.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test11.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test11.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test12.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test12.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test13.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test13.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test14.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test14.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test15.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test15.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test16.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test16.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test17.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test17.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"
	item_test18.get_node("Panel/VBoxContainer/LabelName").text = "Prova"
	item_test18.get_node("Panel/VBoxContainer/LabelPrice").text = "MILLE"

	buy_item_container.add_child(item_test10)
	buy_item_container.add_child(item_test11)
	buy_item_container.add_child(item_test12)
	buy_item_container.add_child(item_test13)
	buy_item_container.add_child(item_test14)
	buy_item_container.add_child(item_test15)
	buy_item_container.add_child(item_test16)
	buy_item_container.add_child(item_test17)
	buy_item_container.add_child(item_test18)


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	pass
