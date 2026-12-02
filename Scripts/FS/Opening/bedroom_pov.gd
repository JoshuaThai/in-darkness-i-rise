extends Control

signal opening_finished


#region References

@onready var cinematic_dialogue: CinematicDialogue = $CinematicDialogue
@onready var eyelid_animation_player: AnimationPlayer = $EyelidAnimationPlayer
@onready var breathing_animation_player: AnimationPlayer = $BreathingAnimationPlayer
@onready var rain_ambience: AudioStreamPlayer = $RainAmbience

#endregion


#region Opening Settings

@export_range(0.1, 10.0, 0.1) var rain_fade_duration: float = 4.0

#endregion


#region Initialization

func _ready() -> void:
	await play_opening()

#endregion


#region Opening Sequence

func play_opening() -> void:
	eyelid_animation_player.play(&"fall_asleep")
	
	await play_internal_monologue()
	
	# Wait until his eyes are completely closed before introducing the voices.
	if eyelid_animation_player.is_playing():
		await eyelid_animation_player.animation_finished
	
	breathing_animation_player.pause()
	
	await play_encouraging_dialogue()
	
	print("Bedroom opening completed.")
	opening_finished.emit()


func play_internal_monologue() -> void:
	await wait(0.8)
	
	await cinematic_dialogue.play_line("I don't want to go back tomorrow.", 3.8, true)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("It's always the same thing.", 4.2, true)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("Will my life [shake rate=12 level=20]always[/shake] be like this?", 5.5, true)


func play_encouraging_dialogue() -> void:
	await wait(1.0)
	
	# The rain fades as the voices begin to reach him.
	fade_rain()
	
	await cinematic_dialogue.play_line("You are not alone.", 3.5)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("We are here for you.", 3.5)
	await wait(0.8)
	
	await cinematic_dialogue.play_line("We'll get through this together.", 4.5)
	await wait(2.0)

#endregion


#region Audio

func fade_rain() -> void:
	var starting_volume: float = db_to_linear(rain_ambience.volume_db)
	
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	tween.tween_method(set_rain_volume, starting_volume, 0.0, rain_fade_duration)
	tween.tween_callback(rain_ambience.stop)


func set_rain_volume(volume: float) -> void:
	rain_ambience.volume_db = linear_to_db(maxf(volume, 0.001))

#endregion


#region Helpers

func wait(duration: float) -> void:
	await get_tree().create_timer(duration, false).timeout

#endregion

	print("Cinematic dialogue test completed.")
