extends Label


func _ready():
	#from project/setting/config/version
	text = "Version: " + str(ProjectSettings.get_setting("application/config/version"))
