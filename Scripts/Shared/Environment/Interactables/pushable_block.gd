class_name PushableBlock
extends CharacterBody2D

@export var push_speed: float = 120.0
@export var gravity: float = 1700.0
@export var maximum_fall_speed: float = 1200.0
@export var locked_z_index: int = -1

var is_locked: bool = false


func _physics_process(delta: float) -> void:
	if is_locked:
		return
	
	velocity.x = 0.0
	velocity.y = minf(
		velocity.y + gravity * delta,
		maximum_fall_speed
	)
	
	move_and_slide()


func push(direction: float, delta: float) -> void:
	if is_locked or not is_on_floor():
		return
	
	move_and_collide(
		Vector2(signf(direction) * push_speed * delta, 0.0)
	)


func lock_on_plate(target_x: float) -> void:
	if is_locked:
		return
	
	is_locked = true
	velocity = Vector2.ZERO
	
	global_position.x = target_x
	
	set_deferred("collision_layer", 0)
	set_deferred("collision_mask", 0)
	
	z_index = locked_z_index
