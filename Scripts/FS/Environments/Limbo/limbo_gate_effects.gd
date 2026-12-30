extends Node2D

@onready var gate: PressureGate = get_parent() as PressureGate
@onready var door: Sprite2D = $"../GateBody/GateVisual"
@onready var rubble: CPUParticles2D = $RubbleParticles
@onready var gate_sound: AudioStreamPlayer2D = $GateSound


func _ready() -> void:
	gate.opening_started.connect(_on_opening_started)


func _on_opening_started() -> void:
	gate_sound.play()
	rubble.restart()
	rubble.emitting = true
	
	var base_x := door.position.x
	var shake := create_tween()
	
	shake.tween_property(door, "position:x", base_x - 3.0, 0.04)
	shake.tween_property(door, "position:x", base_x + 3.0, 0.05)
	shake.tween_property(door, "position:x", base_x - 2.0, 0.05)
	shake.tween_property(door, "position:x", base_x + 2.0, 0.05)
	shake.tween_property(door, "position:x", base_x, 0.06)
