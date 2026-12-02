
extends Control
class_name SettingsMenu
signal closed


#region References

@onready var content: VBoxContainer = $ModalPanel/MarginContainer/Content
@onready var category_buttons: HBoxContainer = content.get_node("CategoryButtons")
@onready var pages: Control = content.get_node("Pages")

@onready var audio_button: Button = category_buttons.get_node("AudioButton")
@onready var display_button: Button = category_buttons.get_node("DisplayButton")
@onready var accessibility_button: Button = category_buttons.get_node("AccessibilityButton")
@onready var controls_button: Button = category_buttons.get_node("ControlsButton")

@onready var audio_page: VBoxContainer = pages.get_node("AudioPage")
@onready var display_page: VBoxContainer = pages.get_node("DisplayPage")
@onready var accessibility_page: VBoxContainer = pages.get_node("AccessibilityPage")
@onready var controls_page: VBoxContainer = pages.get_node("ControlsPage")

@onready var fullscreen_toggle: CheckButton = display_page.get_node("FullscreenToggle")

@onready var modal_panel: PanelContainer = $ModalPanel

@onready var restore_defaults_button: Button = content.get_node("Footer/RestoreDefaultsButton")
@onready var done_button: Button = content.get_node("Footer/DoneButton")

@onready var confirmation_modal: ConfirmationModal = $ConfirmationModal
#endregion


#region Categories

enum Category {
	AUDIO,
	DISPLAY,
	ACCESSIBILITY,
	CONTROLS
}

var current_category: int = Category.AUDIO
var category_group := ButtonGroup.new()

var buttons: Array[Button] = []
var settings_pages: Array[Control] = []

#endregion


#region Settings Controls

var slider_rows: Dictionary = {}
var toggle_controls: Dictionary = {}

#endregion


#region Display Settings

var fullscreen_sync_after: int = 0

#endregion


#region Menu Transitions

@export var transition_duration: float = 0.35

var is_transitioning: bool = false
var restore_return_focus_visible: bool = false

#endregion


#region Initialization

func _ready() -> void:
	setup_categories()
	setup_preferences()
	setup_display_settings()
	setup_footer()
	
	SettingsManager.settings_changed.connect(refresh_settings)
	
	select_category(Category.AUDIO)
	refresh_settings()


func _process(_delta: float) -> void:
	if not display_page.is_visible_in_tree():
		return
	
	if Time.get_ticks_msec() < fullscreen_sync_after:
		return
	
	refresh_fullscreen_state()


func setup_categories() -> void:
	buttons = [audio_button, display_button, accessibility_button, controls_button]
	settings_pages = [audio_page, display_page, accessibility_page, controls_page]
	
	# Keep one category selected at all times.
	category_group.allow_unpress = false
	
	for index in range(buttons.size()):
		var button: Button = buttons[index]
		
		button.toggle_mode = true
		button.button_group = category_group
		button.pressed.connect(select_category.bind(index))


func setup_preferences() -> void:
	slider_rows = {
		"audio": {
			"master_volume": audio_page.get_node("MasterVolumeRow"),
			"music_volume": audio_page.get_node("MusicVolumeRow"),
			"sound_effects_volume": audio_page.get_node("SoundEffectsRow"),
			"ambience_volume": audio_page.get_node("AmbienceRow")
		},
		"display": {
			"brightness": display_page.get_node("BrightnessGroup/BrightnessRow")
		}
	}
	
	toggle_controls = {
		"display": {
			"show_fps": display_page.get_node("ShowFPSToggle")
		},
		"accessibility": {
			"screen_shake": accessibility_page.get_node("ScreenShakeGroup/Toggle"),
			"reduce_flashing": accessibility_page.get_node("ReduceFlashingGroup/Toggle"),
			"subtitles": accessibility_page.get_node("SubtitlesGroup/Toggle")
		}
	}
	
	for section: String in slider_rows:
		for key: String in slider_rows[section]:
			var row: HBoxContainer = slider_rows[section][key]
			var slider: HSlider = row.get_node("Slider")
			
			slider.value_changed.connect(_on_slider_changed.bind(section, key))
	
	for section: String in toggle_controls:
		for key: String in toggle_controls[section]:
			var toggle: CheckButton = toggle_controls[section][key]
			
			toggle.toggled.connect(_on_toggle_changed.bind(section, key))


func setup_display_settings() -> void:
	# Enter fullscreen directly from the player's input on the web.
	if OS.has_feature("web"):
		fullscreen_toggle.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	
	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	
	refresh_fullscreen_state()


func setup_footer() -> void:
	restore_defaults_button.pressed.connect(_on_restore_defaults_pressed)
	done_button.pressed.connect(close_settings)
	
	confirmation_modal.confirmed.connect(_on_restore_defaults_confirmed)
	confirmation_modal.cancelled.connect(_on_restore_defaults_cancelled)


#endregion


#region Category Navigation

func select_category(category: int) -> void:
	if category < 0 or category >= settings_pages.size():
		return
	
	current_category = category
	
	for index in range(settings_pages.size()):
		settings_pages[index].visible = index == current_category
	
	buttons[current_category].button_pressed = true

#endregion


#region Menu Navigation

func open_settings(show_focus: bool = false) -> void:
	if visible or is_transitioning:
		return
	
	is_transitioning = true
	set_controls_interactive(false)
	
	select_category(Category.AUDIO)
	refresh_settings()
	refresh_fullscreen_state()
	
	modulate.a = 0.0
	show()
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 1.0, transition_duration)
	
	await tween.finished
	
	is_transitioning = false
	set_controls_interactive(true)
	
	audio_button.grab_focus(not show_focus)


func close_settings() -> void:
	if not visible or is_transitioning or confirmation_modal.visible:
		return
	
	is_transitioning = true
	set_controls_interactive(false)
	
	# Flush any changes still waiting on the save timer.
	SettingsManager.save_settings()
	
	var tween := create_tween()
	tween.tween_property(self, "modulate:a", 0.0, transition_duration)
	
	await tween.finished
	
	hide()
	is_transitioning = false
	set_controls_interactive(true)
	
	closed.emit()


func set_controls_interactive(enabled: bool) -> void:
	if not enabled:
		var focused_control: Control = get_viewport().gui_get_focus_owner()
		
		if focused_control != null and modal_panel.is_ancestor_of(focused_control):
			focused_control.release_focus()
	
	modal_panel.mouse_behavior_recursive = Control.MOUSE_BEHAVIOR_INHERITED if enabled else Control.MOUSE_BEHAVIOR_DISABLED
	modal_panel.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED if enabled else Control.FOCUS_BEHAVIOR_DISABLED

#endregion


#region Restore Defaults

func _on_restore_defaults_pressed() -> void:
	if is_transitioning or confirmation_modal.visible:
		return
	
	restore_return_focus_visible = restore_defaults_button.has_focus(true)
	
	set_controls_interactive(false)
	
	var title: String = "Restore Defaults?"
	var message: String = "This will reset your settings to their original values."
	var note: String = "Your story progress and current fullscreen mode will not be affected."
	
	confirmation_modal.open_confirmation(title, message, note, "Restore", restore_return_focus_visible)


func _on_restore_defaults_confirmed() -> void:
	SettingsManager.reset_to_defaults()
	SettingsManager.save_settings()
	
	restore_settings_controls()


func _on_restore_defaults_cancelled() -> void:
	restore_settings_controls()


func restore_settings_controls() -> void:
	set_controls_interactive(true)
	
	restore_defaults_button.grab_focus(not restore_return_focus_visible)
	restore_return_focus_visible = false

#endregion


#region Settings Synchronization

func refresh_settings() -> void:
	for section: String in slider_rows:
		for key: String in slider_rows[section]:
			var row: HBoxContainer = slider_rows[section][key]
			var slider: HSlider = row.get_node("Slider")
			var value_label: Label = row.get_node("ValueLabel")
			
			var value: int = int(SettingsManager.get_preference(section, key))
			
			slider.set_value_no_signal(value)
			value_label.text = "%d%%" % value
	
	for section: String in toggle_controls:
		for key: String in toggle_controls[section]:
			var toggle: CheckButton = toggle_controls[section][key]
			var value: bool = bool(SettingsManager.get_preference(section, key))
			
			toggle.set_pressed_no_signal(value)

#endregion


#region Display Functionality

func is_fullscreen() -> bool:
	var window_mode := DisplayServer.window_get_mode()
	
	return window_mode == DisplayServer.WINDOW_MODE_FULLSCREEN or window_mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN


func refresh_fullscreen_state() -> void:
	var enabled: bool = is_fullscreen()
	
	if fullscreen_toggle.button_pressed != enabled:
		fullscreen_toggle.set_pressed_no_signal(enabled)


func _on_fullscreen_toggled(enabled: bool) -> void:
	fullscreen_sync_after = Time.get_ticks_msec() + 350
	
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

#endregion


#region Settings Events

func _on_slider_changed(value: float, section: String, key: String) -> void:
	SettingsManager.set_preference(section, key, roundi(value))


func _on_toggle_changed(enabled: bool, section: String, key: String) -> void:
	SettingsManager.set_preference(section, key, enabled)

#endregion


#region Input

func _unhandled_input(event: InputEvent) -> void:
	if not is_visible_in_tree() or confirmation_modal.visible:
		return
	
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		
		if not is_transitioning:
			close_settings()

#endregion
