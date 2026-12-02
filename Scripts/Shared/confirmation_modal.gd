extends Control
class_name ConfirmationModal

signal confirmed
signal cancelled


#region References

@onready var content: VBoxContainer = $ModalPanel/MarginContainer/Content

@onready var title_label: Label = content.get_node("TitleLabel")
@onready var message_label: Label = content.get_node("MessageLabel")
@onready var note_label: Label = content.get_node("NoteLabel")

@onready var cancel_button: Button = content.get_node("ActionButtons/CancelButton")
@onready var confirm_button: Button = content.get_node("ActionButtons/ConfirmButton")

#endregion


@export var transition_duration: float = 0.25

var is_transitioning: bool = false


#region Initialization

func _ready() -> void:
	hide()
	
	cancel_button.pressed.connect(_on_cancel_pressed)
	confirm_button.pressed.connect(_on_confirm_pressed)

#endregion


#region Modal Transitions

func open_confirmation(title: String, message: String, note: String = "", confirm_text: String = "Confirm", show_focus: bool = false) -> void:
	if visible or is_transitioning:
		return
	
	title_label.text = title
	message_label.text = message
	note_label.text = note
	note_label.visible = not note.is_empty()
	
	confirm_button.text = confirm_text
	
	is_transitioning = true
	set_buttons_interactive(false)
	
	modulate.a = 0.0
	show()
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, transition_duration)
	
	await tween.finished
	
	is_transitioning = false
	set_buttons_interactive(true)
	
	# Keep the safer option selected when navigating with a controller.
	cancel_button.grab_focus(not show_focus)


func close_confirmation(accepted: bool) -> void:
	if not visible or is_transitioning:
		return
	
	is_transitioning = true
	set_buttons_interactive(false)
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, transition_duration)
	
	await tween.finished
	
	hide()
	is_transitioning = false
	
	if accepted:
		confirmed.emit()
	else:
		cancelled.emit()


func set_buttons_interactive(enabled: bool) -> void:
	for button: Button in [cancel_button, confirm_button]:
		button.mouse_filter = Control.MOUSE_FILTER_STOP if enabled else Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_ALL if enabled else Control.FOCUS_NONE

#endregion


#region Input and Button Events

func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_transitioning:
		return
	
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_confirmation(false)


func _on_cancel_pressed() -> void:
	close_confirmation(false)


func _on_confirm_pressed() -> void:
	close_confirmation(true)

#endregion
