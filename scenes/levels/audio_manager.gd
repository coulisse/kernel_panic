class_name AudioManager

var music_tracks: Array[AudioStream] = []
var music_player: AudioStreamPlayer
var gogogo_sound: AudioStream = preload("res://assets/sound/Go Go Go!.wav")

# Callback
var add_child_callback: Callable

func set_add_child_callback(callback: Callable):
	add_child_callback = callback
	load_music_dynamically()


func load_music_dynamically():
	var path = "res://assets/music/"
	var dir = DirAccess.open(path)

	if dir:
		dir.list_dir_begin()
		var file_name = dir.get_next()
		var temp_music: Array = []
		while file_name != "":
			if !dir.current_is_dir():
				# Controlliamo se il file contiene le estensioni audio comuni
				# Gestiamo il fatto che in export diventano .mp3.import o .wav.import
				if (
					file_name.contains(".mp3")
					or file_name.contains(".wav")
					or file_name.contains(".ogg")
				):
					# Puliamo il nome dal suffisso .import
					var clean_path = path + file_name.replace(".import", "")

					# Evitiamo di caricare due volte lo stesso file
					if !temp_music.has(clean_path):
						Log.info("Music track found: ", clean_path)
						temp_music.append(clean_path)

			file_name = dir.get_next()

		dir.list_dir_end()

		# Carichiamo effettivamente le risorse nell'array globale
		music_tracks.clear()
		for p in temp_music:
			var res = load(p)
			if res:
				music_tracks.append(res)
	else:
		Log.error("Music not found in path: ", path)


func play_level_music():
	if music_tracks.is_empty():
		return

	if not music_player:
		music_player = AudioStreamPlayer.new()
		music_player.bus = &"Music"
		if add_child_callback:
			add_child_callback.call(music_player)

	var track_index = randi() % music_tracks.size()
	var selected_track = music_tracks[track_index]

	# Imposta il loop (Godot 4 lo gestisce spesso nel file di import,
	# ma forzarlo via codice assicura il risultato)
	if selected_track is AudioStreamMP3:
		selected_track.loop = true
	elif selected_track is AudioStreamOggVorbis:
		selected_track.loop = true
	# Nota: per i .wav il loop si imposta solitamente nell'interfaccia di importazione

	music_player.stream = selected_track
	music_player.play()


func play_gogogo_sound():
	if gogogo_sound:
		var asp = AudioStreamPlayer.new()
		asp.stream = gogogo_sound
		asp.bus = &"SFX"
		if add_child_callback:
			add_child_callback.call(asp)
		asp.play()
		asp.finished.connect(asp.queue_free)
