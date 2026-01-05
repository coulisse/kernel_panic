extends CanvasLayer

# Riferimenti ai nodi della scena HUD
# Assicurati che i nomi corrispondano a quelli nell'albero della scena!
@onready var health_bar = $Control/HealthBar 
@onready var lives_container = $Control/LivesContainer
@onready var level_label = $Control/EnemyCountLabel

func _ready():
	# Inizializzazione opzionale
	pass

# Funzione per aggiornare la barra della vita
func update_health(hp_value: float):

	if health_bar:
		# Se usi una ProgressBar, il valore va da 0 a 100
		# Usiamo un Tween per rendere il movimento fluido
		var tween = create_tween()
		tween.tween_property(health_bar, "value", hp_value, 0.2)
		
		# Cambia colore se la vita è bassa (opzionale)
		if hp_value < 30:
			health_bar.modulate = Color.MAGENTA
		else:
			health_bar.modulate = Color.CYAN

# Funzione per aggiornare i cuori delle vite
func update_lives(count: int):
	if not lives_container: return
	
	# Puliamo i vecchi cuori
	for child in lives_container.get_children():
		child.queue_free()
	
	# Aggiungiamo i nuovi cuori
	for i in range(count):
		var heart = ColorRect.new()
		heart.custom_minimum_size = Vector2(15, 15)
		heart.color = Color.MAGENTA
		lives_container.add_child(heart)

func update_level_name(number_of_enemies: int):
	level_label.text = "Enemies:" + str(number_of_enemies)		
