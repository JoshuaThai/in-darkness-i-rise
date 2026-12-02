extends Control


#region Rain Settings

@export var drop_count: int = 30

@export var minimum_speed: float = 180.0
@export var maximum_speed: float = 340.0

@export var minimum_length: float = 18.0
@export var maximum_length: float = 38.0

@export var minimum_opacity: float = 0.15
@export var maximum_opacity: float = 0.35

@export var rain_slant: float = 0.24
@export var rain_color: Color = Color("#EEEEEE")

#endregion


class RainDrop:
	var position: Vector2
	var speed: float
	var length: float
	var opacity: float
	var thickness: float


var rain_drops: Array[RainDrop] = []


#region Initialization

func _ready() -> void:
	create_rain()


func create_rain() -> void:
	rain_drops.clear()
	
	for index in range(drop_count):
		var drop := RainDrop.new()
		
		reset_drop(drop)
		
		# Spread the initial drops across the window.
		drop.position = Vector2(randf_range(0.0, size.x), randf_range(0.0, size.y))
		
		rain_drops.append(drop)
	
	queue_redraw()


func reset_drop(drop: RainDrop) -> void:
	drop.speed = randf_range(minimum_speed, maximum_speed)
	drop.length = randf_range(minimum_length, maximum_length)
	drop.opacity = randf_range(minimum_opacity, maximum_opacity)
	drop.thickness = randf_range(1.5, 3.0)
	
	var spawn_width: float = size.x + size.y * rain_slant
	
	drop.position = Vector2(randf_range(0.0, spawn_width), -drop.length - 2.0)

#endregion


#region Rain Movement

func _process(delta: float) -> void:
	for drop: RainDrop in rain_drops:
		var movement := Vector2(-rain_slant, 1.0) * drop.speed
		
		drop.position += movement * delta
		
		# Recycle each drop once it leaves the window.
		if drop.position.y > size.y + 2.0 or drop.position.x < -2.0:
			reset_drop(drop)
	
	queue_redraw()

#endregion


#region Drawing

func _draw() -> void:
	for drop: RainDrop in rain_drops:
		var end_position: Vector2 = drop.position + Vector2(-rain_slant, 1.0) * drop.length
		var drop_color: Color = rain_color
		
		drop_color.a = drop.opacity
		
		draw_line(drop.position, end_position, drop_color, drop.thickness, true)

#endregion
