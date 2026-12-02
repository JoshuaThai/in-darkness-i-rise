
extends CheckButton


#region Animation Settings

@export var animation_duration: float = 0.22

const TEXTURE_SIZE: Vector2 = Vector2(68.0, 36.0)
const TRACK_SIZE: Vector2 = Vector2(64.0, 30.0)
const TRACK_OFFSET: Vector2 = Vector2(2.0, 3.0)

const HANDLE_RADIUS: float = 11.0
const HANDLE_OFF_X: float = 19.0
const HANDLE_ON_X: float = 51.0
const HANDLE_Y: float = 18.0

#endregion


#region Colors

const TRACK_OFF_COLOR: Color = Color("#303630")
const TRACK_ON_COLOR: Color = Color("#777E76")

const BORDER_OFF_COLOR: Color = Color("#414941")
const BORDER_ON_COLOR: Color = Color("#929991")

const HANDLE_OFF_COLOR: Color = Color("#929991")
const HANDLE_ON_COLOR: Color = Color("#D0D3CB")

const DISABLED_TRACK_OFF_COLOR: Color = Color("#232826")
const DISABLED_TRACK_ON_COLOR: Color = Color("#414941")

const DISABLED_BORDER_OFF_COLOR: Color = Color("#303630")
const DISABLED_BORDER_ON_COLOR: Color = Color("#515751")

const DISABLED_HANDLE_OFF_COLOR: Color = Color("#515751")
const DISABLED_HANDLE_ON_COLOR: Color = Color("#777E76")

#endregion


var slide_progress: float = 0.0
var track_style := StyleBoxFlat.new()


#region Initialization

func _ready() -> void:
	slide_progress = 1.0 if button_pressed else 0.0
	
	# Hide the original icons without changing their layout space.
	add_theme_color_override("button_checked_color", Color.TRANSPARENT)
	add_theme_color_override("button_unchecked_color", Color.TRANSPARENT)
	
	track_style.set_corner_radius_all(15)
	track_style.set_border_width_all(1)
	track_style.anti_aliasing = true
	
	queue_redraw()

#endregion


#region Animation

func _process(delta: float) -> void:
	var target_progress: float = 1.0 if button_pressed else 0.0
	
	# Keep hidden toggles synchronized with their actual state.
	if not is_visible_in_tree():
		slide_progress = target_progress
		return
	
	var animation_step: float = delta / maxf(animation_duration, 0.001)
	
	slide_progress = move_toward(slide_progress, target_progress, animation_step)
	
	queue_redraw()

#endregion


#region Drawing

func _draw() -> void:
	var progress: float = smoothstep(0.0, 1.0, slide_progress)
	
	var track_color: Color
	var border_color: Color
	var handle_color: Color
	
	if disabled:
		track_color = DISABLED_TRACK_OFF_COLOR.lerp(DISABLED_TRACK_ON_COLOR, progress)
		border_color = DISABLED_BORDER_OFF_COLOR.lerp(DISABLED_BORDER_ON_COLOR, progress)
		handle_color = DISABLED_HANDLE_OFF_COLOR.lerp(DISABLED_HANDLE_ON_COLOR, progress)
	else:
		track_color = TRACK_OFF_COLOR.lerp(TRACK_ON_COLOR, progress)
		border_color = BORDER_OFF_COLOR.lerp(BORDER_ON_COLOR, progress)
		handle_color = HANDLE_OFF_COLOR.lerp(HANDLE_ON_COLOR, progress)
		
		if has_focus(true):
			border_color = Color.WHITE
	
	var origin := Vector2(size.x - TEXTURE_SIZE.x, (size.y - TEXTURE_SIZE.y) / 2.0)
	
	track_style.bg_color = track_color
	track_style.border_color = border_color
	
	draw_style_box(track_style, Rect2(origin + TRACK_OFFSET, TRACK_SIZE))
	
	var handle_x: float = lerpf(HANDLE_OFF_X, HANDLE_ON_X, progress)
	var handle_position := origin + Vector2(handle_x, HANDLE_Y)
	
	draw_circle(handle_position, HANDLE_RADIUS, handle_color, true, -1.0, true)

#endregion
