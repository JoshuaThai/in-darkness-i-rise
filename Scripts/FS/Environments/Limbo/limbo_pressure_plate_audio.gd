extends AudioStreamPlayer2D


func _ready() -> void:
	get_parent().connect("activated", _on_plate_activated)


func _on_plate_activated() -> void:
	play()
