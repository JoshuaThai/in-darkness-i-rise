
extends Button


#region Underline Settings

@export var fade_duration: float = 0.25
@export var underline_thickness: float = 2.0
@export var underline_padding: float = 12.0
@export var underline_bottom_offset: float = 3.0

@export var underline_color: Color = Color("#ADB4AB")
@export var hover_width: float = 0.65
@export var hover_opacity: float = 0.45

#endregion


var current_width: float = 0.0
var current_opacity: float = 0.0


func _ready() -> void:
	if button_pressed and not disabled:
		current_width = 1.0
		current_opacity = 1.0
	
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	
	var target_width: float = 0.0
	var target_opacity: float = 0.0
	
	if not disabled:
		if button_pressed:
			target_width = 1.0
			target_opacity = 1.0
		elif has_focus(true):
			target_width = hover_width
			target_opacity = 1.0
		elif is_hovered():
			target_width = hover_width
			target_opacity = hover_opacity
	
	var animation_step: float = delta / maxf(fade_duration, 0.001)
	
	current_width = move_toward(current_width, target_width, animation_step)
	current_opacity = move_toward(current_opacity, target_opacity, animation_step)
	
	queue_redraw()


func _draw() -> void:
	if current_opacity <= 0.0 or current_width <= 0.0:
		return
	
	var font: Font = get_theme_font("font")
	var font_size: int = get_theme_font_size("font_size")
	var text_width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	
	# Follow the text width instead of the full button width.
	var maximum_width: float = minf(text_width + underline_padding * 2.0, size.x - 8.0)
	var line_width: float = maximum_width * current_width
	
	var center_x: float = size.x / 2.0
	var line_y: float = size.y - underline_bottom_offset
	
	var start_position := Vector2(center_x - line_width / 2.0, line_y)
	var end_position := Vector2(center_x + line_width / 2.0, line_y)
	
	var line_color: Color = underline_color
	var line_thickness: float = underline_thickness
	
	if has_focus(true) and not disabled:
		line_color = Color.WHITE
		line_thickness += 1.0
	
	line_color.a *= current_opacity
	
	draw_line(start_position, end_position, line_color, line_thickness, true)
