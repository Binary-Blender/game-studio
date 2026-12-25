extends Node

const Demo := preload("res://game/demo.gd")


func _ready() -> void:
	var demo := Demo.new()
	add_child(demo)
	demo.start(self)
