extends Sprite2D

@export var opening_top: float = -321.0

@onready var gate_body: AnimatableBody2D = get_parent() as AnimatableBody2D
@onready var resting_y: float = position.y
@onready var source_size: Vector2 = texture.get_size()


func _ready() -> void:
	region_enabled = true
	update_clip()


func _process(_delta: float) -> void:
	update_clip()


func update_clip() -> void:
	var door_top := gate_body.position.y + resting_y
	
	var hidden_rows := clampi(
		ceili((opening_top - door_top) / scale.y),
		0,
		int(source_size.y)
	)
	
	visible = hidden_rows < int(source_size.y)
	
	if not visible:
		return
	
	position.y = resting_y + hidden_rows * scale.y
	
	region_rect = Rect2(
		0,
		hidden_rows,
		source_size.x,
		source_size.y - hidden_rows
	)
