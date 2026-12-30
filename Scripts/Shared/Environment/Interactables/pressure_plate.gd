extends Area2D
signal activated

@export var gate: PressureGate
@export var lock_block_on_activation: bool = true
@export var activation_tolerance: float = 12.0

var is_activated: bool = false

@onready var plate_visual: CanvasItem = $PlateVisual


func _physics_process(_delta: float) -> void:
	if is_activated or not is_instance_valid(gate):
		return
	
	for body in get_overlapping_bodies():
		if body is PushableBlock:
			if body.is_locked or not body.is_on_floor():
				continue
			
			if absf(body.global_position.x - global_position.x) <= activation_tolerance:
				is_activated = true
				
				update_activated_visual()
				
				if lock_block_on_activation:
					body.lock_on_plate(global_position.x)
				
				activated.emit()
				gate.open_gate()
				gate.open_gate()
				break


func update_activated_visual() -> void:
	if plate_visual is Sprite2D:
		if plate_visual.hframes * plate_visual.vframes > 1:
			plate_visual.frame = 1
	
	elif plate_visual is ColorRect:
		plate_visual.color = Color("#A0A0A0")
