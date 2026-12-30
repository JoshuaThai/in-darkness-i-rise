@tool
extends StaticBody2D

@export_range(3, 12000, 1) var section_width: int = 480:
	set(value):
		section_width = value
		_refresh_section()

@export_range(120, 2000, 1) var section_depth: int = 230:
	set(value):
		section_depth = value
		_refresh_section()


func _ready() -> void:
	_refresh_section()


func _refresh_section() -> void:
	if not is_node_ready():
		return

	var collision := $CollisionShape2D as CollisionShape2D
	var floor_texture := $FloorTexture as Sprite2D
	var ground_fill := $GroundFill as ColorRect

	var rectangle := RectangleShape2D.new()
	rectangle.size = Vector2(section_width, section_depth)
	collision.shape = rectangle
	collision.position = rectangle.size / 2.0

	floor_texture.centered = false
	floor_texture.scale = Vector2(3, 3)
	floor_texture.position = Vector2(0, -72)
	floor_texture.region_enabled = true
	floor_texture.region_rect = Rect2(0, 0, section_width / 3.0, 64)
	floor_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_texture.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_texture.z_index = -1

	ground_fill.position = Vector2.ZERO
	ground_fill.size = Vector2(section_width, section_depth)
	ground_fill.color = Color("#191919")
	ground_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground_fill.z_index = -2
