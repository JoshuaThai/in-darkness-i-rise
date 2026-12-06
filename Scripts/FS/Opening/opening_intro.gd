extends Control

signal opening_finished

const BEDROOM_SCENE: PackedScene = preload("res://Scenes/FS/Opening/bedroom_pov.tscn")
const LEVEL_01_SCENE: String = "res://Scenes/FS/Levels/level_01.tscn"

@onready var shot_container: Control = $ShotContainer
@onready var coming_home: Control = $ShotContainer/ComingHome
@onready var concerned_parents: Control = $ShotContainer/ConcernedParents
@onready var hallway: Control = $ShotContainer/Hallway

@onready var cinematic_dialogue: CinematicDialogue = $CinematicDialogue
@onready var rain_ambience: AudioStreamPlayer = $RainAmbience
@onready var fade_overlay: ColorRect = $FadeOverlay

@onready var shots: Array[Control] = [coming_home, concerned_parents, hallway]


func _ready() -> void:
	fade_overlay.show()
	fade_overlay.modulate.a = 1.0
	
	show_shot(coming_home)
	rain_ambience.play()
	
	await play_opening()


#region Opening Sequence

func play_opening() -> void:
	await play_coming_home()
	await play_concerned_parents()
	await play_hallway()
	await play_bedroom()


func play_coming_home() -> void:
	await fade_screen(0.0, 1.0)
	await wait(3.0)


func play_concerned_parents() -> void:
	await transition_to(concerned_parents)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("Mom: Freddie? How was school?", 3.5)
	await wait(0.4)
	
	await cinematic_dialogue.play_line("Freddie: Fine.", 1.8)
	await wait(0.5)
	
	await cinematic_dialogue.play_line("Dad: Everything okay, son?", 3.5)
	await wait(1.2)


func play_hallway() -> void:
	# The rain becomes quieter as Freddie moves farther into the house.
	var rain_tween: Tween = create_tween()
	rain_tween.tween_property(rain_ambience, "volume_db", -12.0, 1.5)
	
	await transition_to(hallway)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("I think I'll just lie down for a while...", 3.5, true)
	await wait(0.6)
	
	await cinematic_dialogue.play_line("Maybe if I fall asleep, I can forget about everything.", 4.5, true)
	await wait(0.5)


func play_bedroom() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade_overlay, "modulate:a", 1.0, 1.0)
	tween.tween_property(rain_ambience, "volume_db", -45.0, 1.0)
	
	await tween.finished
	
	rain_ambience.stop()
	show_shot(null)
	await wait(0.5)
	
	# Load the bedroom only when needed so its opening doesn't start early.
	var bedroom = BEDROOM_SCENE.instantiate()
	
	if not bedroom.has_signal("opening_finished"):
		push_error("BedroomPOV is missing its opening_finished signal.")
		bedroom.free()
		return
	
	shot_container.add_child(bedroom)
	
	await fade_screen(0.0, 0.6)
	await bedroom.opening_finished

	fade_overlay.modulate.a = 1.0

	print("Story 1 opening completed.")
	opening_finished.emit()

	# The dream world begins once the bedroom sequence finishes.
	var error: Error = get_tree().change_scene_to_file(LEVEL_01_SCENE)

	if error != OK:
		push_error("Unable to load Level 01: " + error_string(error))

#endregion


#region Transitions

func show_shot(active_shot: Control) -> void:
	for shot in shots:
		var is_active: bool = shot == active_shot
		
		shot.visible = is_active
		shot.process_mode = Node.PROCESS_MODE_INHERIT if is_active else Node.PROCESS_MODE_DISABLED


func transition_to(next_shot: Control) -> void:
	await fade_screen(1.0, 0.6)
	show_shot(next_shot)
	await fade_screen(0.0, 0.6)


func fade_screen(target_alpha: float, duration: float) -> void:
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade_overlay, "modulate:a", target_alpha, duration)
	
	await tween.finished


func wait(duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout

#endregion
