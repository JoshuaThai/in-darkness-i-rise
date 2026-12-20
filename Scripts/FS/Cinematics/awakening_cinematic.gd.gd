extends Node
class_name AwakeningCinematic


#region References

@onready var cinematic: InGameCinematics = $"../InGameCinematics"
@onready var freddie: CharacterBody2D = $"../Freddie"
@onready var animated_sprite: AnimatedSprite2D = $"../Freddie/AnimatedSprite2D"
@onready var camera: Camera2D = $"../Freddie/Camera2D"
#endregion


#region Configuration

@export_group("Cinematic Camera")

@export var cinematic_zoom: Vector2 = Vector2(1.8, 1.8)
@export var cinematic_camera_position: Vector2 = Vector2(0, -150)

@export_range(0.1, 5.0, 0.1)
var camera_transition_duration: float = 1.2
@export var voice_sound: AudioStream

@export_range(0.5, 2.0, 0.05)
var voice_pitch: float = 1.0

@export var initial_delay: float = 0.6

var has_played: bool = false

#endregion

var original_camera_zoom: Vector2
var original_camera_position: Vector2

#region Awakening Sequence


func play() -> void:
	if has_played:
		return
	
	has_played = true
	
	freddie.velocity = Vector2.ZERO
	freddie.set_physics_process(false)
	
	animated_sprite.play(&"idle")
	
	original_camera_zoom = camera.zoom
	original_camera_position = camera.position
	
	# Allow the player to observe the environment.
	await wait(initial_delay)
	
	# Zoom toward Freddie while the cinematic bars appear.
	var camera_tween: Tween = animate_camera(
		cinematic_zoom,
		cinematic_camera_position
	)
	
	await cinematic.begin_cinematic()
	
	if camera_tween.is_running():
		await camera_tween.finished
	
	# Freddie examines his unfamiliar surroundings.
	face_left()
	await wait(0.8)
	
	face_right()
	await wait(0.6)
	
	await say("...")
	await say("Where... am I?")
	await say("Wasn't I just in my room?")
	
	face_left()
	await say("Why is everything so dark...?")
	
	face_right()
	await say("Is anyone here?")
	
	await say("...")
	await say("I don't know where I am, but...")
	await say("I can't just stay here.")
	await say("There has to be a way out.")
	
	# Freddie faces the direction of progression.
	face_right()
	
	# Restore the gameplay camera while the bars retract.
	camera_tween = animate_camera(
		original_camera_zoom,
		original_camera_position
	)
	
	await cinematic.end_cinematic()
	
	if camera_tween.is_running():
		await camera_tween.finished

#endregion


#region Dialogue Helpers

func say(line_text: String) -> void:
	await cinematic.play_line(
		"FREDDIE",
		line_text,
		true,
		voice_sound,
		voice_pitch
	)

#endregion


#region Character Direction

func face_left() -> void:
	animated_sprite.flip_h = true
	
	# Preserve Freddie's existing horizontal sprite alignment.
	animated_sprite.position.x = absf(animated_sprite.position.x)


func face_right() -> void:
	animated_sprite.flip_h = false
	
	animated_sprite.position.x = -absf(animated_sprite.position.x)

#endregion


#region Timing

func wait(duration: float) -> void:
	await get_tree().create_timer(duration).timeout

#endregion


#region Cinematic Camera

func animate_camera(
	target_zoom: Vector2,
	target_position: Vector2
) -> Tween:
	var tween: Tween = create_tween()
	
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	tween.tween_property(
		camera,
		"zoom",
		target_zoom,
		camera_transition_duration
	)
	
	tween.tween_property(
		camera,
		"position",
		target_position,
		camera_transition_duration
	)
	
	return tween

#endregion
