extends Control

@export var main_menu_scene: PackedScene
@export var fade_duration: float = 0.5

@onready var video_player: VideoStreamPlayer = $VideoContainer/VideoPlayer
@onready var fade_overlay: ColorRect = $FadeOverlay

var transitioning: bool = false


func _ready() -> void:
	fade_overlay.modulate.a = 0.0
	
	video_player.finished.connect(finish_intro)
	
	video_player.play()


#region Input

func _input(event: InputEvent) -> void:
	if transitioning:
		return
	
	if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		finish_intro()
		
	elif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			get_viewport().set_input_as_handled()
			finish_intro()

#endregion


#region Scene Transition

func finish_intro() -> void:
	if transitioning:
		return
	
	transitioning = true
	
	# Fade out the intro and its audio before opening the main menu.
	var tween: Tween = create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade_overlay, "modulate:a", 1.0, fade_duration)
	tween.tween_property(video_player, "volume_db", -45.0, fade_duration)
	
	await tween.finished

	# Ensure the screen is completely black before removing the video.
	fade_overlay.modulate.a = 1.0
	fade_overlay.show()

	await RenderingServer.frame_post_draw

	video_player.hide()
	video_player.stop()

	await RenderingServer.frame_post_draw
	
	if main_menu_scene == null:
		push_error("StudioIntro: Main menu scene has not been assigned.")
		return
	
	var error: Error = get_tree().change_scene_to_packed(main_menu_scene)
	
	if error != OK:
		push_error("Unable to load the main menu: " + error_string(error))

#endregion
