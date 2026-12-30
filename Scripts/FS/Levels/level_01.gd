extends Node2D

@export var fall_boundary: float = 1200.0
@export var entrance_fade_duration: float = 1.2
@export var ending_fade_duration: float = 1.0
@export var main_menu_scene: PackedScene

@export_group("Debug")
@export var debug_start_after_first_puzzle: bool = false

@onready var freddie: CharacterBody2D = $Freddie
@onready var spawn_point: Marker2D = $SpawnPoint

@onready var debug_spawn_point: Marker2D = $DebugSpawnPoint

@onready var demo_end_trigger: Area2D = $DemoEndTrigger
@onready var fade_overlay: ColorRect = $CinematicUI/FadeOverlay
@onready var demo_end: Control = $CinematicUI/DemoEnd
@onready var return_button: Button = $CinematicUI/DemoEnd/Content/ReturnButton
@onready var awakening_cinematic: AwakeningCinematic = $AwakeningCinematic

var entering_level: bool = true
var demo_finished: bool = false


func _ready() -> void:
	respawn_player()
	
	demo_end.hide()
	return_button.disabled = true
	
	fade_overlay.show()
	fade_overlay.modulate.a = 1.0
	
	# Freddie cannot move until the entrance fade finishes.
	freddie.set_physics_process(false)
	
	demo_end_trigger.body_entered.connect(_on_demo_end_trigger_body_entered)
	return_button.pressed.connect(return_to_main_menu)
	return_button.focus_entered.connect(_on_return_button_focus_entered)
	return_button.focus_exited.connect(_on_return_button_focus_exited)
	
	await fade_screen(0.0, entrance_fade_duration)
	
	fade_overlay.hide()
	
	# Play Freddie's introductory cinematic before
	# allowing the player to begin exploring LIMBO.
	if not use_debug_spawn():
		await awakening_cinematic.play()
	
	entering_level = false
	freddie.set_physics_process(true)

#region Player Respawning

func _physics_process(_delta: float) -> void:
	if entering_level or demo_finished:
		return
	
	if freddie.global_position.y > fall_boundary:
		respawn_player()


func use_debug_spawn() -> bool:
	return OS.is_debug_build() and debug_start_after_first_puzzle


func respawn_player() -> void:
	freddie.velocity = Vector2.ZERO
	
	if use_debug_spawn():
		freddie.global_position = debug_spawn_point.global_position
	else:
		freddie.global_position = spawn_point.global_position
	
	# Immediately reposition the camera after respawning.
	var camera: Camera2D = freddie.get_node_or_null("Camera2D") as Camera2D
	
	if camera != null:
		camera.reset_smoothing()

#endregion


#region Demo Ending

func _on_demo_end_trigger_body_entered(body: Node2D) -> void:
	if body != freddie or demo_finished or entering_level:
		return
	
	# Prevent the ending from triggering more than once.
	demo_finished = true
	
	freddie.velocity = Vector2.ZERO
	freddie.set_physics_process(false)
	
	fade_overlay.show()
	await fade_screen(1.0, ending_fade_duration)
	
	demo_end.modulate.a = 0.0
	demo_end.show()
	
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(demo_end, "modulate:a", 1.0, 0.8)
	
	await tween.finished
	
	return_button.disabled = false
	return_button.grab_focus()


func return_to_main_menu() -> void:
	return_button.disabled = true
	
	if main_menu_scene == null:
		push_error("Level01: Main menu scene has not been assigned.")
		return_button.disabled = false
		return_button.grab_focus()
		return
	
	var error: Error = get_tree().change_scene_to_packed(main_menu_scene)
	
	if error != OK:
		push_error("Unable to return to the main menu: " + error_string(error))
		return_button.disabled = false
		return_button.grab_focus()


func _on_return_button_focus_entered() -> void:
	return_button.text = "‹  Return to Main Menu  ›"


func _on_return_button_focus_exited() -> void:
	return_button.text = "Return to Main Menu"

#endregion


#region Transitions

func fade_screen(target_alpha: float, duration: float) -> void:
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade_overlay, "modulate:a", target_alpha, duration)
	
	await tween.finished

#endregion
