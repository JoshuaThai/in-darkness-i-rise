
extends Button

# Animation settings
@export var fade_duration: float = 0.25
@export var dot_radius: float = 3.0
@export var dot_spacing: float = 24.0
@export var dot_slide_distance: float = 10.0

# Button colors
const NORMAL_COLOR: Color = Color("#929991")
const HOVER_COLOR: Color = Color("#E2E6DF")
const PRESSED_COLOR: Color = Color("#FFFFFF")
const DISABLED_COLOR: Color = Color("#515751")
const DOT_COLOR: Color = Color("#D0D3CB")

var highlight_amount: float = 0.0


func _ready() -> void:
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	_update_text_color()


func _process(delta: float) -> void:
	var highlighted: bool = not disabled and (
		is_hovered() or has_focus(true)
	)

	var target: float = 1.0 if highlighted else 0.0

	# Smoothly transition between normal and highlighted.
	var previous_amount: float = highlight_amount

	highlight_amount = move_toward(
		highlight_amount,
		target,
		delta / maxf(fade_duration, 0.001)
	)

	if previous_amount != highlight_amount:
		_update_text_color()
		queue_redraw()


func _update_text_color() -> void:
	var current_color: Color = NORMAL_COLOR.lerp(
		HOVER_COLOR,
		highlight_amount
	)

	add_theme_color_override("font_color", current_color)
	add_theme_color_override("font_hover_color", current_color)
	add_theme_color_override("font_focus_color", current_color)
	add_theme_color_override("font_pressed_color", PRESSED_COLOR)
	add_theme_color_override("font_hover_pressed_color", PRESSED_COLOR)
	add_theme_color_override("font_disabled_color", DISABLED_COLOR)


func _draw() -> void:
	if disabled or highlight_amount <= 0.0:
		return

	# Measure the text using the button's assigned font.
	var button_font: Font = get_theme_font("font")
	var font_size: int = get_theme_font_size("font_size")

	var text_width: float = button_font.get_string_size(
		text,
		HORIZONTAL_ALIGNMENT_LEFT,
		-1,
		font_size
	).x

	# Calculate the center of the button.
	var center: Vector2 = size / 2.0

	# Move the dots inward as they fade in.
	var slide: float = dot_slide_distance * (
		1.0 - highlight_amount
	)

	var distance: float = (
		text_width / 2.0 + dot_spacing + slide
	)

	var left_dot := Vector2(center.x - distance, center.y)
	var right_dot := Vector2(center.x + distance, center.y)

	_draw_glowing_dot(left_dot)
	_draw_glowing_dot(right_dot)


func _draw_glowing_dot(position: Vector2) -> void:
	# Outer glow.
	var outer_glow: Color = DOT_COLOR
	outer_glow.a = highlight_amount * 0.05

	draw_circle(
		position, dot_radius * 3.0,
		outer_glow, true, -1.0, true
	)

	# Inner glow.
	var inner_glow: Color = DOT_COLOR
	inner_glow.a = highlight_amount * 0.12

	draw_circle(
		position, dot_radius * 1.8,
		inner_glow, true, -1.0, true
	)

	# Main dot.
	var core: Color = DOT_COLOR
	core.a = highlight_amount * 0.9

	draw_circle(
		position, dot_radius,
		core, true, -1.0, true
	)
