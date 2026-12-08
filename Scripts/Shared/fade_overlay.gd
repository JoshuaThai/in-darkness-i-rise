extends CanvasLayer

signal fade_finished

@export_group("Transition Settings")
@export_range(0.1, 5.0, 0.1) var fade_duration: float = 0.8
@export_range(0.0, 5.0, 0.1) var fade_delay: float = 0.0
@export var fade_color: Color = Color.BLACK
@export var autoplay: bool = true

var overlay: ColorRect
var is_fading: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	follow_viewport_enabled = false
	
	configure_overlay()
	
	if autoplay:
		await fade_in()
	else:
		overlay.hide()


#region Configuration

func configure_overlay() -> void:
	# Generate a full-screen overlay without requiring manual node setup.
	overlay = ColorRect.new()
	overlay.name = "Overlay"
	
	overlay.color = fade_color
	overlay.modulate = Color.WHITE
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.focus_mode = Control.FOCUS_NONE
	
	add_child(overlay)
	
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

#endregion


#region Transitions

func fade_in() -> void:
	if is_fading:
		return
	
	is_fading = true
	
	overlay.modulate.a = 1.0
	overlay.show()
	
	# Render a black frame first to prevent unwanted flashes.
	await RenderingServer.frame_post_draw
	
	if fade_delay > 0.0:
		await get_tree().create_timer(fade_delay).timeout
	
	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(overlay, "modulate:a", 0.0, fade_duration)
	
	await tween.finished
	
	overlay.hide()
	is_fading = false
	
	fade_finished.emit()

#endregion
