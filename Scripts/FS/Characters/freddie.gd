extends CharacterBody2D

@export var movement_speed: float = 250.0
@export var running_speed: float = 500.0
@export var acceleration: float = 2500.0
@export var deceleration: float = 3000.0
@export var jump_velocity: float = -650.0
@export var gravity: float = 1700.0
@export var maximum_fall_speed: float = 1200.0

@export var sprite_horizontal_offset: float = 12.0

var was_airborne: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D


#region Initialization

func _ready() -> void:
	animated_sprite.play(&"idle")
	animated_sprite.set_frame_and_progress(0, 0.0)

#endregion


#region Movement

func _physics_process(delta: float) -> void:
	apply_gravity(delta)
	handle_movement(delta)
	handle_jump()
	
	move_and_slide()
	push_blocks(delta)
	update_animation()


func apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)


func handle_movement(delta: float) -> void:
	var direction: float = Input.get_axis("move_left", "move_right")
	var target_speed: float = movement_speed
	
	if Input.is_action_pressed("sprint"):
		target_speed = running_speed
	
	if direction != 0.0:
		velocity.x = move_toward(velocity.x, direction * target_speed, acceleration * delta)
		
		# Keep the sprite aligned with the direction Fredd is facing.
		animated_sprite.flip_h = direction < 0.0
		animated_sprite.position.x = sprite_horizontal_offset if animated_sprite.flip_h else -sprite_horizontal_offset
	else:
		velocity.x = move_toward(velocity.x, 0.0, deceleration * delta)


func handle_jump() -> void:
	if Input.is_action_just_pressed("jump") and is_on_floor():
		velocity.y = jump_velocity


func push_blocks(delta: float) -> void:
	var direction := Input.get_axis("move_left", "move_right")
	
	if is_zero_approx(direction):
		return
	
	for i in get_slide_collision_count():
		var collision := get_slide_collision(i)
		var collider := collision.get_collider()
	
		if collider is PushableBlock:
			if collision.get_normal().x * direction < -0.7:
				collider.push(direction, delta)
				break

#endregion


#region Animation

func update_animation() -> void:
	# Handle jumping and falling before grounded animations.
	if not is_on_floor():
		was_airborne = true
		
		if velocity.y < 0.0:
			if animated_sprite.animation != &"jump":
				animated_sprite.play(&"jump")
		else:
			if animated_sprite.animation != &"fall":
				animated_sprite.play(&"fall")
		
		return
	
	# Play the landing animation when Fredd touches the ground.
	if was_airborne:
		was_airborne = false
		animated_sprite.play(&"land")
		return
	
	# Let the landing animation finish without locking movement.
	if animated_sprite.animation == &"land" and animated_sprite.is_playing():
		return
	
	var next_animation: StringName = &"idle"
	var horizontal_speed: float = absf(get_real_velocity().x)
	
	# Determine the grounded animation from Fredd's movement speed.
	if horizontal_speed > 5.0:
		if horizontal_speed > movement_speed + 5.0:
			next_animation = &"run"
		else:
			next_animation = &"walk"
	
	if animated_sprite.animation != next_animation or not animated_sprite.is_playing():
		animated_sprite.play(next_animation)

#endregion

#region Dialogue Control

func set_dialogue_locked(locked: bool) -> void:
	if locked:
		velocity = Vector2.ZERO
		was_airborne = false
		animated_sprite.play(&"idle")
	
	set_physics_process(not locked)

#endregion
