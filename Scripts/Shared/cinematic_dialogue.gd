extends Control
class_name CinematicDialogue


#region References

@onready var dialogue_label: RichTextLabel = $DialogueLabel

#endregion


#region Dialogue Settings

const THOUGHT_COLOR: Color = Color("#E2E2E2")
const SPOKEN_COLOR: Color = Color("#F0F0F0")

@export_range(0.0, 2.0, 0.05) var fade_duration: float = 0.4

var is_playing: bool = false

#endregion


#region Initialization

func _ready() -> void:
	dialogue_label.bbcode_enabled = true
	dialogue_label.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	dialogue_label.text = ""
	dialogue_label.modulate.a = 0.0

#endregion


#region Dialogue Playback

func play_line(line_text: String, duration: float, is_thought: bool = false, characters_per_second: float = 0.0) -> void:
	if is_playing:
		push_warning("A dialogue line is already playing.")
		return
	
	if line_text.is_empty() or duration <= 0.0:
		return
	
	is_playing = true
	
	dialogue_label.modulate.a = 0.0
	dialogue_label.visible_ratio = 1.0
	dialogue_label.text = format_dialogue(line_text, is_thought)
	
	var transition_time: float = minf(fade_duration, duration / 2.0)
	var reveal_time: float = 0.0
	
	if characters_per_second > 0.0:
		var character_count: int = dialogue_label.get_total_character_count()
		
		# Leave enough time to read the completed sentence.
		var available_time: float = maxf(duration - transition_time - 0.8, 0.0)
		reveal_time = minf(character_count / characters_per_second, available_time)
	
	var entrance_time: float = maxf(transition_time, reveal_time)
	var hold_time: float = maxf(duration - entrance_time - transition_time, 0.0)
	
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	
	tween.tween_property(dialogue_label, "modulate:a", 1.0, transition_time)
	
	if reveal_time > 0.0:
		dialogue_label.visible_ratio = 0.0
		
		# Reveal the letters while the dialogue fades in.
		tween.parallel().tween_property(dialogue_label, "visible_ratio", 1.0, reveal_time).set_trans(Tween.TRANS_LINEAR)
	
	if hold_time > 0.0:
		tween.tween_interval(hold_time)
	
	tween.tween_property(dialogue_label, "modulate:a", 0.0, transition_time)
	
	await tween.finished
	
	dialogue_label.text = ""
	dialogue_label.visible_ratio = 1.0
	is_playing = false

#endregion


#region Dialogue Formatting

func format_dialogue(line_text: String, is_thought: bool) -> String:
	var dialogue_color: Color = THOUGHT_COLOR if is_thought else SPOKEN_COLOR
	
	if is_thought:
		line_text = "[i]" + line_text + "[/i]"
	
	return "[color=#" + dialogue_color.to_html(false) + "]" + line_text + "[/color]"

#endregion
