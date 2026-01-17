# DebugCanvas.gd
extends Node2D


func _ready():
	# Abilita/disabilita la visibilità in base al setting
	visible = ProjectSettings.get_setting("custom/debug/show_debug_path")


func _process(_delta):
	queue_redraw()


func _draw():
	var main = get_parent()

	if "debug_paths" in main:
		for p in main.debug_paths:
			if p.size() > 1:
				# 1. Disegna il percorso verde
				draw_polyline(p, Color.GREEN, 1.0)

				# 2. Pallino Giallo = Punto di Spawn del nemico (Inizio path)
				draw_circle(p[0], 6.0, Color.YELLOW)

				# 3. Pallino Bianco = Destinazione del path (Fine path)
				# p[p.size() - 1] è l'ultimo coordinata del percorso
				var end_point = p[p.size() - 1]
				draw_circle(end_point, 8.0, Color.WHITE)
