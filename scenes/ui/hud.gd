extends CanvasLayer

# Riferimenti ai nodi della scena HUD
# Assicurati che i nomi corrispondano a quelli nell'albero della scena!
@onready var health_bar = $Control/VBoxContainer/HealthBar
@onready var shield_bar = $Control/VBoxContainer/ShieldBar
@onready var lives_container = $Control/LivesContainer
#@onready var level_label = $EnemyCountLabel
@onready var level_number = $VBoxContainer/LevelNumber
@onready var enemies_label = $VBoxContainer/EnemyCountLabel
@onready var data_number = $Control/VBoxContainer/DataNumber

func _ready():
	# Inizializzazione opzionale
	shield_bar.modulate = Color.WHITE
	health_bar.modulate = Color.CYAN

# Funzione per aggiornare la barra della vita
func update_health(hp_value: float):

	if health_bar:
		# Se usi una ProgressBar, il valore va da 0 a 100
		# Usiamo un Tween per rendere il movimento fluido
		var tween = create_tween()
		tween.tween_property(health_bar, "value", hp_value, 0.2)
		
		# Cambia colore se la vita è bassa (opzionale)
		if hp_value < 30:
			health_bar.modulate = Color.RED
		else:
			health_bar.modulate = Color.CYAN

# Funzione per aggiornare i cuori delle vite
#func update_lives(count: int):
#	if not lives_container: return
#	
#	# Puliamo i vecchi cuori
#	for child in lives_container.get_children():
#		child.queue_free()
#	
#	# Aggiungiamo i nuovi cuori
#	for i in range(count):
#		var heart = ColorRect.new()
#		heart.custom_minimum_size = Vector2(15, 15)
#		heart.color = Color.MAGENTA
#		lives_container.add_child(heart)

func update_shield(shd_value: float):
	if shield_bar:
		var tween = create_tween()
		tween.tween_property(shield_bar, "value", shd_value, 0.1)
		# Colore scudo: Magenta quando basso, Blu quando carico
		if shd_value < 20:
			shield_bar.modulate = Color.YELLOW
		else:
			shield_bar.modulate = Color.WHITE

func update_enemies_number (number: int):
	if number == 0:
		enemies_label.text = "Stage cleared"
	else: 
		enemies_label.text = "Enemies: " + str(number)		

func update_level_number (number: int):
	level_number.text = "Level: " + str(number)	
	
func update_data_money (number: int):
	data_number.text = "%010d" % number + " [ kb ]"
