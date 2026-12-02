extends Control
class_name CreditsMenu

signal closed


#region References

@onready var back_button: Button = $ModalPanel/MarginContainer/Content/Footer/BackButton

#endregion


#region Menu Settings

@export var transition_duration: float = 0.35

var is_transitioning: bool = false

#endregion


#region Initialization

func _ready() -> void:
	back_button.pressed.connect(close_credits)

#endregion


#region Menu Navigation

func open_credits(show_focus: bool = false) -> void:
	if visible or is_transitioning:
		return
	
	is_transitioning = true
	set_controls_interactive(false)
	
	modulate.a = 0.0
	show()
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, transition_duration)
	
	await tween.finished
	
	is_transitioning = false
	set_controls_interactive(true)
	
	back_button.grab_focus(not show_focus)


func close_credits() -> void:
	if not visible or is_transitioning:
		return
	
	is_transitioning = true
	set_controls_interactive(false)
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, transition_duration)
	
	await tween.finished
	
	hide()
	is_transitioning = false
	set_controls_interactive(true)
	
	closed.emit()


func set_controls_interactive(enabled: bool) -> void:
	back_button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
	back_button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

#endregion


#region Input

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		
		if not is_transitioning:
			close_credits()

#endregion
