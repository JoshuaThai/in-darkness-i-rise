extends CanvasLayer
class_name InGameCinematics


#region Signals

signal cinematic_started
signal line_advanced
signal cinematic_finished

#endregion


#region References

@onready var interface_root: Control = $Interface

@onready var top_bar: ColorRect = $Interface/TopBar
@onready var bottom_bar: ColorRect = $Interface/BottomBar

@onready var dialogue_container: Control = $Interface/DialogueContainer
@onready var speaker_label: Label = $Interface/DialogueContainer/SpeakerLabel
@onready var dialogue_label: RichTextLabel = $Interface/DialogueContainer/DialogueLabel
@onready var continue_indicator: Label = $Interface/DialogueContainer/ContinueIndicator

@onready var dialogue_audio: AudioStreamPlayer = $DialogueAudio

@onready var dialogue_background: Panel = get_node_or_null("Interface/DialogueContainer/DialogueBackground") as Panel
#endregion


#region Configuration

@export_range(0.05, 3.0, 0.05)
var bar_transition_duration: float = 0.65

@export_range(1.0, 100.0, 1.0)
var characters_per_second: float = 35.0

@export var advance_action: StringName = &"interact"
@export var secondary_advance_action: StringName = &"cinematic_advance"

@export_range(1, 10, 1)
var characters_per_beep: int = 3

#endregion


#region State

enum State {
	CLOSED,
	TRANSITIONING,
	READY,
	TYPING,
	WAITING
}

var state: State = State.CLOSED
var cinematic_bars_enabled: bool = true

var default_dialogue_top: float
var default_dialogue_bottom: float
var default_continue_left: float
var default_continue_right: float

var top_bar_height: float
var bottom_bar_height: float

var character_progress: float = 0.0
var total_characters: int = 0
var last_beep_character: int = 0

#endregion


#region Initialization

func _ready() -> void:
	# Preserve the heights configured in the Inspector.
	top_bar_height = top_bar.offset_bottom - top_bar.offset_top
	bottom_bar_height = bottom_bar.offset_bottom - bottom_bar.offset_top
	
	dialogue_label.bbcode_enabled = true
	dialogue_label.threaded = false
	dialogue_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	
	speaker_label.text = ""
	dialogue_label.text = ""
	
	continue_indicator.hide()
	dialogue_container.hide()
	
	default_dialogue_top = dialogue_container.offset_top
	default_dialogue_bottom = dialogue_container.offset_bottom
	
	default_continue_left = continue_indicator.offset_left
	default_continue_right = continue_indicator.offset_right
	
	set_dialogue_layout(true)
	
	# Start with both cinematic bars outside the viewport.
	set_bar_progress(0.0)
	interface_root.hide()

#endregion


#region Cinematic Transitions


func begin_cinematic(show_bars: bool = true) -> void:
	if state != State.CLOSED:
		return

	state = State.TRANSITIONING

	cinematic_bars_enabled = show_bars

	top_bar.visible = show_bars
	bottom_bar.visible = show_bars

	set_bar_progress(0.0)
	set_dialogue_layout(show_bars)

	interface_root.show()
	dialogue_container.hide()

	if cinematic_bars_enabled:
		await animate_bars(0.0, 1.0)

	state = State.READY
	cinematic_started.emit()


func end_cinematic() -> void:
	if state != State.READY:
		return
	
	state = State.TRANSITIONING
	
	dialogue_audio.stop()
	continue_indicator.hide()
	dialogue_container.hide()
	
	speaker_label.text = ""
	dialogue_label.text = ""
	
	if cinematic_bars_enabled:
		await animate_bars(1.0, 0.0)
	
	interface_root.hide()
	state = State.CLOSED
	
	cinematic_finished.emit()


func set_dialogue_layout(show_bars: bool) -> void:
	var vertical_shift: float = 0.0 if show_bars else 24.0
	var indicator_shift: float = 0.0 if show_bars else 200.0
	
	dialogue_container.offset_top = default_dialogue_top - vertical_shift
	dialogue_container.offset_bottom = default_dialogue_bottom - vertical_shift
	
	continue_indicator.offset_left = default_continue_left - indicator_shift
	continue_indicator.offset_right = default_continue_right - indicator_shift
	
	if dialogue_background != null:
		dialogue_background.visible = not show_bars


func animate_bars(start: float, target: float) -> void:
	var tween: Tween = create_tween()
	
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	tween.tween_method(
		set_bar_progress,
		start,
		target,
		bar_transition_duration
	)
	
	await tween.finished


func set_bar_progress(progress: float) -> void:
	# Move the top bar downward into the viewport.
	top_bar.offset_top = -top_bar_height * (1.0 - progress)
	top_bar.offset_bottom = top_bar_height * progress
	
	# Move the bottom bar upward into the viewport.
	bottom_bar.offset_top = -bottom_bar_height * progress
	bottom_bar.offset_bottom = bottom_bar_height * (1.0 - progress)

#endregion


#region Dialogue Playback

func play_line(
	speaker: String,
	line_text: String,
	is_thought: bool = false,
	voice_sound: AudioStream = null,
	voice_pitch: float = 1.0
) -> void:
	if state != State.READY:
		push_warning("Cinematic is not ready for a new dialogue line.")
		return
	
	speaker_label.text = speaker
	speaker_label.visible = not speaker.is_empty()
	
	dialogue_audio.stop()
	dialogue_audio.stream = voice_sound
	dialogue_audio.pitch_scale = voice_pitch
	
	continue_indicator.hide()
	
	character_progress = 0.0
	last_beep_character = 0
	
	# Thoughts use italics, while spoken dialogue uses regular text.
	if is_thought:
		dialogue_label.text = "[i]" + line_text + "[/i]"
	else:
		dialogue_label.text = line_text
	
	total_characters = dialogue_label.get_total_character_count()
	dialogue_label.visible_characters = 0
	
	dialogue_container.show()
	
	state = State.TYPING
	
	if total_characters == 0:
		finish_typing()
	
	# Wait until the player advances the completed line.
	await line_advanced


func _process(delta: float) -> void:
	if state != State.TYPING:
		return
	
	character_progress += characters_per_second * delta
	
	var visible_count: int = mini(
		int(character_progress),
		total_characters
	)
	
	if visible_count > dialogue_label.visible_characters:
		dialogue_label.visible_characters = visible_count
		
		play_dialogue_beep(visible_count)
	
	if visible_count >= total_characters:
		finish_typing()


func finish_typing() -> void:
	dialogue_label.visible_characters = -1
	
	dialogue_audio.stop()
	continue_indicator.show()
	
	state = State.WAITING

#endregion


#region Dialogue Input


func _input(event: InputEvent) -> void:
	# Do not intercept gameplay input outside cinematics.
	if state == State.CLOSED:
		return
	
	# Allow both interaction and cinematic-specific inputs.
	var wants_to_advance: bool = (
		event.is_action_pressed(advance_action)
		or event.is_action_pressed(secondary_advance_action)
	)
	
	if not wants_to_advance:
		return
	
	get_viewport().set_input_as_handled()
	
	match state:
		State.TYPING:
			# Complete the current dialogue line.
			finish_typing()
		
		State.WAITING:
			# Advance to the next dialogue line.
			continue_indicator.hide()
			state = State.READY
			
			line_advanced.emit()


#endregion


#region Dialogue Audio

func play_dialogue_beep(visible_count: int) -> void:
	if dialogue_audio.stream == null:
		return
	
	if visible_count - last_beep_character < characters_per_beep:
		return
	
	last_beep_character = visible_count
	
	if not dialogue_audio.playing:
		dialogue_audio.play()

#endregion
