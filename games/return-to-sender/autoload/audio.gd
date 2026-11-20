extends Node
## Music and sound effects. Autoloaded as `Audio`. ui-audio owns this file.
##
## Audio.music("depot") / Audio.sfx("confirm"). Unknown ids are ignored, so
## anyone can call these before the sounds exist.


func music(_id: String) -> void:
	pass


func sfx(_id: String) -> void:
	pass
