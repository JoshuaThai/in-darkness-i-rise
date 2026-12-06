
extends Control


#region References

@onready var intro_player: AnimationPlayer = $IntroAnimationPlayer
@onready var menu_buttons: VBoxContainer = $MenuButtons

@onready var new_game_button: Button = $MenuButtons/NewGameButton
@onready var continue_button: Button = $MenuButtons/ContinueButton
@onready var settings_button: Button = $MenuButtons/SettingsButton
@onready var credits_button: Button = $MenuButtons/CreditsButton
@onready var exit_button: Button = $MenuButtons/ExitButton

@onready var title_group: Control = $TitleGroup
@onready var story_selection: StorySelection = $StorySelection

@onready var settings_menu: SettingsMenu = $SettingsMenu
@onready var credits_menu: CreditsMenu = $CreditsMenu
#endregion


const INTRO_ANIMATION: StringName = &"menu_intro"
const FS_OPENING_SCENE: String = "res://Scenes/FS/Opening/opening_intro.tscn"
const JT_OPENING_SCENE: String = "res://Scenes/JT/Opening/opening_bedroom.tscn"

var intro_playing: bool = true
var story_return_button: Button
var story_return_focus_visible: bool = false

var settings_return_focus_visible: bool = false
var credits_return_focus_visible: bool = false

#region Initialization

func _ready() -> void:
	connect_buttons()
	
	# Browser games don't need an Exit button.
	exit_button.visible = not OS.has_feature("web")
	
	SaveManager.save_changed.connect(_on_save_changed)
	refresh_continue_button()
	
	intro_player.animation_finished.connect(_on_intro_finished)
	story_selection.story_selected.connect(_on_story_selected)
	story_selection.closed.connect(_on_story_selection_closed)
	settings_menu.closed.connect(_on_settings_menu_closed)
	credits_menu.closed.connect(_on_credits_menu_closed)
	play_intro()


func connect_buttons() -> void:
	new_game_button.pressed.connect(_on_new_game_pressed)
	continue_button.pressed.connect(_on_continue_pressed)
	settings_button.pressed.connect(_on_settings_pressed)
	credits_button.pressed.connect(_on_credits_pressed)
	exit_button.pressed.connect(_on_exit_pressed)

#endregion


#region Menu Introduction

func play_intro() -> void:
	intro_playing = true
	set_menu_interactive(false)
	
	intro_player.play(INTRO_ANIMATION)
	intro_player.seek(0.0, true)


func skip_intro() -> void:
	if not intro_playing:
		return
	
	var intro_length: float = intro_player.get_animation(
		INTRO_ANIMATION
	).length
	
	# Jump to the final frame without resetting the visuals.
	intro_player.seek(intro_length, true)
	intro_player.stop(true)
	
	finish_intro()


func finish_intro() -> void:
	intro_playing = false
	set_menu_interactive(true)


func _on_intro_finished(animation_name: StringName) -> void:
	if animation_name == INTRO_ANIMATION:
		finish_intro()


func _input(event: InputEvent) -> void:
	if not intro_playing:
		return
	
	var skip_requested: bool = event.is_action_pressed("ui_accept")
	
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			skip_requested = true
	
	if skip_requested:
		# The input that skips the intro shouldn't also press a button.
		get_viewport().set_input_as_handled()
		skip_intro()


func set_menu_interactive(enabled: bool) -> void:
	# Invisible buttons can still receive input during a fade.
	for child in menu_buttons.get_children():
		if child is Button:
			child.mouse_filter = (
				Control.MOUSE_FILTER_STOP if enabled
				else Control.MOUSE_FILTER_IGNORE
			)
			
			child.focus_mode = (
				Control.FOCUS_ALL if enabled
				else Control.FOCUS_NONE
			)

#endregion


#region Story Selection


func open_story_selection(selection_mode: StringName, source_button: Button) -> void:
	if story_selection.visible:
		return
	
	story_return_button = source_button
	story_return_focus_visible = source_button.has_focus(true)
	
	set_menu_interactive(false)
	
	var save_states: Dictionary = SaveManager.get_save_states()
	
	# New Game also needs to account for saves that can't be loaded.
	if selection_mode == StorySelection.MODE_NEW_GAME:
		save_states = {
			"fs": SaveManager.save_exists(&"fs"),
			"jt": SaveManager.save_exists(&"jt")
		}
	
	fade_main_menu(0.0)
	
	story_selection.open_selection(selection_mode, save_states, story_return_focus_visible)


func fade_main_menu(target_alpha: float) -> Tween:
	var tween := create_tween().set_parallel(true)
	
	tween.tween_property(
		title_group, "modulate:a", target_alpha,
		story_selection.transition_duration
	)
	
	tween.tween_property(
		menu_buttons, "modulate:a", target_alpha,
		story_selection.transition_duration
	)
	
	return tween


func _on_story_selection_closed() -> void:
	var tween := fade_main_menu(1.0)
	
	await tween.finished
	
	set_menu_interactive(true)
	
	if is_instance_valid(story_return_button):
		story_return_button.grab_focus(
			not story_return_focus_visible
		)


func _on_story_selected(story_id: StringName, selection_mode: StringName, overwrite: bool) -> void:
	if selection_mode == StorySelection.MODE_NEW_GAME:
		start_new_story(story_id, overwrite)
	elif selection_mode == StorySelection.MODE_CONTINUE:
		continue_story(story_id)


func load_story_scene(story_id: String) -> void:
	#if story_id != "fs":
		#return
	if story_id == "fs":
		var error: Error = get_tree().change_scene_to_file(FS_OPENING_SCENE)

		if error != OK:
			push_error("Unable to load Story 1: " + error_string(error))
	if story_id == "jt":
		var error: Error = get_tree().change_scene_to_file(JT_OPENING_SCENE)

		if error != OK:
			push_error("Unable to load Story 2: " + error_string(error))


#endregion


#region Save Management


func refresh_continue_button() -> void:
	continue_button.disabled = not SaveManager.has_any_save()


func _on_save_changed(_story_id: StringName) -> void:
	refresh_continue_button()


func start_new_story(story_id: StringName, overwrite: bool = false) -> void:
	var error: Error = SaveManager.create_save(story_id, {}, overwrite)
	
	if error != OK:
		story_selection.show_save_error(story_id, "Unable to create save.")
		push_error("Could not create save for %s: %s" % [story_id, error_string(error)])
		return
	
	print("Starting new story: ", story_id)
	
	story_selection.close_selection()
	
	# Load the selected story once its opening scene is ready.
	load_story_scene(story_id)


func continue_story(story_id: StringName) -> void:
	var save_data: Dictionary = SaveManager.load_save(story_id)
	
	if save_data.is_empty():
		story_selection.show_save_error(story_id, "Unable to load save.")
		refresh_continue_button()
		return
	
	print("Continuing story: ", story_id)
	print("Saved progress: ", save_data["progress"])
	
	story_selection.close_selection()
	
	# Resume from the saved checkpoint once gameplay is implemented.
	load_story_scene(story_id)

#endregion


#region Button Events

func _on_new_game_pressed() -> void:
	open_story_selection(
		StorySelection.MODE_NEW_GAME,
		new_game_button
	)


func _on_continue_pressed() -> void:
	open_story_selection(
		StorySelection.MODE_CONTINUE,
		continue_button
	)


func _on_settings_pressed() -> void:
	if intro_playing or settings_menu.visible or story_selection.visible:
		return
	
	settings_return_focus_visible = settings_button.has_focus(true)
	
	set_menu_interactive(false)
	fade_main_menu(0.0)
	
	settings_menu.open_settings(settings_return_focus_visible)


func _on_credits_pressed() -> void:
	if intro_playing or credits_menu.visible or settings_menu.visible or story_selection.visible:
		return
	
	credits_return_focus_visible = credits_button.has_focus(true)
	
	set_menu_interactive(false)
	fade_main_menu(0.0)
	
	credits_menu.open_credits(credits_return_focus_visible)


func _on_exit_pressed() -> void:
	get_tree().quit()


func _on_settings_menu_closed() -> void:
	var tween: Tween = fade_main_menu(1.0)
	
	await tween.finished
	
	set_menu_interactive(true)
	
	settings_button.grab_focus(not settings_return_focus_visible)
	settings_return_focus_visible = false


func _on_credits_menu_closed() -> void:
	var tween: Tween = fade_main_menu(1.0)
	
	await tween.finished
	
	set_menu_interactive(true)
	
	credits_button.grab_focus(not credits_return_focus_visible)
	credits_return_focus_visible = false


#endregion
