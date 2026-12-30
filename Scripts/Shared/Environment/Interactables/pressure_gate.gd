class_name PressureGate
extends Node2D

signal opening_started
signal opening_finished

@export var open_distance: float = 339.0
@export var open_duration: float = 1.2
@export var opening_delay: float = 0.0

var is_open: bool = false

@onready var gate_body: AnimatableBody2D = $GateBody


func open_gate() -> void:
	if is_open:
		return

	is_open = true
	opening_started.emit()

	var target_y := gate_body.position.y - open_distance
	var tween := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)

	if opening_delay > 0.0:
		tween.tween_interval(opening_delay)

	tween.tween_property(
		gate_body,
		"position:y",
		target_y,
		open_duration
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	tween.finished.connect(func(): opening_finished.emit())
