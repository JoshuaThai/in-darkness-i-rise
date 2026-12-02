extends Control
class_name StorySelection

signal story_selected(story_id: StringName, selection_mode: StringName, overwrite: bool)
signal closed


#region Constants

const MODE_NEW_GAME: StringName = &"new_game"
const MODE_CONTINUE: StringName = &"continue"

const NORMAL_BORDER: Color = Color("#414941")
const HOVER_BORDER: Color = Color("#ADB4AB")
const PRESSED_BORDER: Color = Color("#E2E6DF")
const DISABLED_BORDER: Color = Color("#303530")

#endregion


#region References

@onready var content: VBoxContainer = $ModalPanel/MarginContainer/Content

@onready var mode_label: Label = content.get_node("Header/ModeLabel")
@onready var subtitle_label: Label = content.get_node("Header/SubtitleLabel")

@onready var fs_card: Control = content.get_node("StoryCards/FSCard")
@onready var jt_card: Control = content.get_node("StoryCards/JTCard")

@onready var fs_hitbox: Button = fs_card.get_node("Hitbox")
@onready var jt_hitbox: Button = jt_card.get_node("Hitbox")

@onready var back_button: Button = content.get_node("Footer/BackButton")
@onready var confirmation_modal: ConfirmationModal = $ConfirmationModal

#endregion


#region Variables

@export var transition_duration: float = 0.35
@export var highlight_speed: float = 12.0

var current_mode: StringName = MODE_NEW_GAME
var is_transitioning: bool = false

var pending_story_id: StringName = &""
var pending_focus_visible: bool = false

#endregion


#region Initialization

func _ready() -> void:
	hide()
	
	prepare_card(fs_card)
	prepare_card(jt_card)
	
	fs_hitbox.pressed.connect(_on_fs_pressed)
	jt_hitbox.pressed.connect(_on_jt_pressed)
	back_button.pressed.connect(close_selection)
	
	confirmation_modal.confirmed.connect(_on_overwrite_confirmed)
	confirmation_modal.cancelled.connect(_on_overwrite_cancelled)


func prepare_card(card: Control) -> void:
	var frame: PanelContainer = card.get_node("Frame")
	
	# Each card needs its own style so their borders can animate independently.
	var style := frame.get_theme_stylebox("panel").duplicate() as StyleBoxFlat
	
	frame.add_theme_stylebox_override("panel", style)

#endregion


#region Opening and Closing

func open_selection(selection_mode: StringName, save_states: Dictionary = {}, show_focus: bool = false) -> void:
	if visible or is_transitioning:
		return
	
	current_mode = selection_mode
	is_transitioning = true
	
	update_header()
	
	update_card_state(fs_card, save_states.get("fs", false))
	update_card_state(jt_card, save_states.get("jt", false))
	
	set_controls_interactive(false)
	
	modulate.a = 0.0
	show()
	
	var tween := create_tween()
	tween.tween_property(
		self, "modulate:a", 1.0, transition_duration
	)
	
	await tween.finished
	
	is_transitioning = false
	set_controls_interactive(true)
	
	if not fs_hitbox.disabled:
		fs_hitbox.grab_focus(not show_focus)
	elif not jt_hitbox.disabled:
		jt_hitbox.grab_focus(not show_focus)
	else:
		back_button.grab_focus(not show_focus)


func close_selection() -> void:
	if not visible or is_transitioning:
		return
	
	is_transitioning = true
	set_controls_interactive(false)
	
	var tween := create_tween()
	tween.tween_property(
		self, "modulate:a", 0.0, transition_duration
	)
	
	await tween.finished
	
	hide()
	is_transitioning = false
	
	closed.emit()


func set_controls_interactive(enabled: bool) -> void:
	for button: Button in [fs_hitbox, jt_hitbox, back_button]:
		button.mouse_filter = (
			Control.MOUSE_FILTER_STOP if enabled
			else Control.MOUSE_FILTER_IGNORE
		)
		
		button.focus_mode = (
			Control.FOCUS_ALL if enabled
			else Control.FOCUS_NONE
		)


func _unhandled_input(event: InputEvent) -> void:
	if not visible or is_transitioning or confirmation_modal.visible:
		return
	
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close_selection()


#endregion


#region Story States

func update_header() -> void:
	if current_mode == MODE_NEW_GAME:
		mode_label.text = "Choose Your Story"
		subtitle_label.text = "Two journeys. Two paths toward hope."
	else:
		mode_label.text = "Continue Your Journey"
		subtitle_label.text = "Your story is not over yet."


func update_card_state(card: Control, has_save: bool) -> void:
	var hitbox: Button = card.get_node("Hitbox")
	var frame: PanelContainer = card.get_node("Frame")
	
	var status_label: Label = card.get_node(
		"Frame/MarginContainer/Content/StatusLabel"
	)
	
	hitbox.disabled = (
		current_mode == MODE_CONTINUE and not has_save
	)
	
	if current_mode == MODE_NEW_GAME:
		status_label.text = (
			"Start Over" if has_save else "Begin Journey"
		)
	else:
		status_label.text = (
			"Continue Journey" if has_save
			else "No Saved Progress"
		)
	
	frame.modulate = (
		Color(0.65, 0.65, 0.65, 0.85)
		if hitbox.disabled else Color.WHITE
	)
	
	var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	
	style.border_color = (
		DISABLED_BORDER if hitbox.disabled else NORMAL_BORDER
	)


func show_save_error(story_id: StringName, message: String) -> void:
	var card: Control = fs_card if story_id == &"fs" else jt_card
	var status_label: Label = card.get_node("Frame/MarginContainer/Content/StatusLabel")
	
	status_label.text = message


#endregion


#region Card Animations

func _process(delta: float) -> void:
	if not visible:
		return
	
	animate_card(fs_card, delta)
	animate_card(jt_card, delta)


func animate_card(card: Control, delta: float) -> void:
	var hitbox: Button = card.get_node("Hitbox")
	var frame: PanelContainer = card.get_node("Frame")
	
	var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	
	var target_color: Color = NORMAL_BORDER
	
	if hitbox.disabled:
		target_color = DISABLED_BORDER
	elif not is_transitioning and not confirmation_modal.visible:
		if hitbox.is_pressed():
			target_color = PRESSED_BORDER
		elif hitbox.is_hovered() or hitbox.has_focus(true):
			target_color = HOVER_BORDER
	
	var weight: float = 1.0 - exp(-highlight_speed * delta)
	
	style.border_color = style.border_color.lerp(
		target_color, weight
	)

#endregion


#region Overwrite Confirmation

func request_overwrite(story_id: StringName) -> void:
	pending_story_id = story_id
	
	var card: Control = fs_card if story_id == &"fs" else jt_card
	var hitbox: Button = card.get_node("Hitbox")
	var story_name: Label = card.get_node("Frame/MarginContainer/Content/StoryName")
	
	pending_focus_visible = hitbox.has_focus(true)
	
	set_controls_interactive(false)
	
	var message: String = "You already have a save in %s.\nStarting a new journey will replace your existing save." % story_name.text
	var note: String = "Your progress in the other story will not be affected."
	
	confirmation_modal.open_confirmation("Start Over?", message, note, "Start Over", pending_focus_visible)


func restore_story_controls() -> void:
	set_controls_interactive(true)
	
	var hitbox: Button = fs_hitbox if pending_story_id == &"fs" else jt_hitbox
	
	if not hitbox.disabled:
		hitbox.grab_focus(not pending_focus_visible)
	else:
		back_button.grab_focus(not pending_focus_visible)
	
	pending_story_id = &""
	pending_focus_visible = false


func _on_overwrite_confirmed() -> void:
	var selected_story: StringName = pending_story_id
	
	restore_story_controls()
	
	story_selected.emit(selected_story, current_mode, true)


func _on_overwrite_cancelled() -> void:
	restore_story_controls()

#endregion


#region Button Events

func _on_fs_pressed() -> void:
	select_story(&"fs")


func _on_jt_pressed() -> void:
	select_story(&"jt")



func select_story(story_id: StringName) -> void:
	if is_transitioning or confirmation_modal.visible:
		return
	
	if current_mode == MODE_NEW_GAME and SaveManager.save_exists(story_id):
		request_overwrite(story_id)
		return
	
	story_selected.emit(story_id, current_mode, false)


#endregion
