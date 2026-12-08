extends CharacterBody2D

@export var movement_speed: float = 350.0
@export var acceleration: float = 2200.0
@export var deceleration: float = 2600.0
@export var jump_velocity: float = -650.0
@export var gravity: float = 1700.0
@export var maximum_fall_speed: float = 1200.0

@export var sprite_horizontal_offset: float = 12.0
@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


#region Movement

func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	handle_movement(delta)
	handle_jump()
	
	move_and_slide()


func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)


func handle_movement(delta: float) -> void:
	var direction: float = Input.get_axis("move_left", "move_right")
	
	if not is_zero_approx(direction):
		velocity.x = move_toward(velocity.x, direction * movement_speed, acceleration * delta)
		
		animated_sprite.flip_h = direction < 0.0
		
		# Keep Fredd's body centered when changing direction.
		animated_sprite.position.x = sprite_horizontal_offset if animated_sprite.flip_h else -sprite_horizontal_offset
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)


func handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity

#endregion
