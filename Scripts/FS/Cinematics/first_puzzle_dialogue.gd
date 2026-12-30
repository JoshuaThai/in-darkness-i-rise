extends Node2D

@export var voice_sound: AudioStream

@onready var freddie: CharacterBody2D = $"../../Freddie"
@onready var dialogue: InGameCinematics = $"../../InGameCinematics"
@onready var gate: PressureGate = $"../RuinedGate"
@onready var approach_trigger: Area2D = $ApproachTrigger

var before_played: bool = false
var after_played: bool = false
var after_pending: bool = false
var dialogue_running: bool = false


func _ready() -> void:
	gate.opening_finished.connect(_on_gate_opening_finished)


func _physics_process(_delta: float) -> void:
	if dialogue_running or dialogue.state != InGameCinematics.State.CLOSED:
		return
	
	if not freddie.is_physics_processing() or not freddie.is_on_floor():
		return
	
	if after_pending and not after_played:
		after_pending = false
		after_played = true
		before_played = true
	
		play_dialogue([
			"It worked...",
			"I wonder what else is hidden in these ruins.",
			"If I run into more of these mechanisms, I'll have to figure them out."
		])
	
	elif not before_played and approach_trigger.overlaps_body(freddie):
		before_played = true
	
		play_dialogue([
			"Hm...?",
			"That stone doesn't seem to be part of the ruins.",
			"Maybe I can use it somehow."
		])


func _on_gate_opening_finished() -> void:
	if not after_played:
		after_pending = true


func play_dialogue(lines: Array[String]) -> void:
	dialogue_running = true
	
	freddie.set_dialogue_locked(true)
	
	await dialogue.begin_cinematic(false)
	
	for line in lines:
		await dialogue.play_line("Freddie", line, true, voice_sound)
	
	await dialogue.end_cinematic()
	
	freddie.set_dialogue_locked(false)
	
	dialogue_running = false
