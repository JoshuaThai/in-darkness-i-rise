extends RefCounted


#region Movement State

# All coordinates and speeds are in the battle stage's 1920 x 1080 design
# space, not in the exploration physics world.
var avatar: AnimatedSprite2D
var home_position: Vector2
var position: Vector2
var velocity: Vector2 = Vector2.ZERO
var minimum_x: float
var maximum_x: float
var grounded: bool = true
var returning: bool = false

var walk_speed: float = 375.0
var sprint_speed: float = 750.0
var acceleration: float = 3750.0
var deceleration: float = 4500.0
var jump_speed: float = 975.0
var gravity: float = 2550.0
var maximum_fall_speed: float = 1800.0
var return_speed: float = 1100.0

#endregion


#region Setup

func configure(
	sprite: AnimatedSprite2D,
	left_limit: float,
	right_limit: float
) -> void:
	avatar = sprite
	home_position = sprite.position
	position = home_position
	
	# Account for the current character's canvas width at its battle scale.
	var half_width: float = 100.0
	
	if has_animation(&"idle"):
		var frame_texture: Texture2D = avatar.sprite_frames.get_frame_texture(&"idle", 0)
		
		if frame_texture != null:
			half_width = maxf(
				float(frame_texture.get_width()) * absf(avatar.scale.x) * 0.5,
				half_width
			)
	
	minimum_x = minf(left_limit + half_width, home_position.x)
	maximum_x = maxf(right_limit - half_width, home_position.x)
	position = home_position
	velocity = Vector2.ZERO
	grounded = true
	returning = false


func begin_defense() -> void:
	returning = false
	velocity = Vector2.ZERO
	grounded = is_equal_approx(position.y, home_position.y)
	
	if grounded:
		play_idle()

#endregion


#region Defense Movement

func step(delta: float, direction: float, sprinting: bool, jump_pressed: bool) -> void:
	if not is_instance_valid(avatar):
		return
	
	var target_speed: float = sprint_speed if sprinting else walk_speed
	var horizontal_target: float = clampf(direction, -1.0, 1.0) * target_speed
	var change_rate: float = acceleration if not is_zero_approx(direction) else deceleration
	
	velocity.x = move_toward(velocity.x, horizontal_target, change_rate * delta)
	
	if not is_zero_approx(direction):
		avatar.flip_h = direction < 0.0
	
	# A jump requires a fresh press while standing on the battle floor.
	if jump_pressed and grounded:
		velocity.y = -jump_speed
		grounded = false
	
	var landed: bool = integrate_vertical(delta)
	integrate_horizontal(delta)
	avatar.position = position
	update_animation(landed)


func integrate_horizontal(delta: float) -> void:
	var requested_x: float = position.x + velocity.x * delta
	position.x = clampf(requested_x, minimum_x, maximum_x)
	
	if not is_equal_approx(position.x, requested_x):
		velocity.x = 0.0


func integrate_vertical(delta: float) -> bool:
	if grounded:
		return false
	
	velocity.y = minf(velocity.y + gravity * delta, maximum_fall_speed)
	position.y += velocity.y * delta
	
	if position.y >= home_position.y:
		position.y = home_position.y
		velocity.y = 0.0
		grounded = true
		return true
	
	return false

#endregion


#region End of Turn

func start_return() -> void:
	returning = true


func step_return(delta: float) -> bool:
	if not returning or not is_instance_valid(avatar):
		return true
	
	# Let a jump finish naturally. Never teleport a player out of the air.
	if not grounded:
		step(delta, 0.0, false, false)
		return false
	
	# Wait for the existing landing animation if present and non-looping.
	if is_landing():
		velocity = Vector2.ZERO
		return false
	
	var distance: float = home_position.x - position.x
	
	if absf(distance) <= return_speed * delta:
		position = home_position
		avatar.position = position
		velocity = Vector2.ZERO
		grounded = true
		returning = false
		avatar.flip_h = false
		play_idle()
		return true
	
	avatar.flip_h = distance < 0.0
	velocity = Vector2(signf(distance) * return_speed, 0.0)
	position.x = move_toward(position.x, home_position.x, return_speed * delta)
	avatar.position = position
	play_if_available(&"run", &"walk")
	return false

#endregion


#region Sprite Animation

func has_animation(animation: StringName) -> bool:
	return (
		is_instance_valid(avatar)
		and avatar.sprite_frames != null
		and avatar.sprite_frames.has_animation(animation)
		and avatar.sprite_frames.get_frame_count(animation) > 0
	)


func is_landing() -> bool:
	return (
		has_animation(&"land")
		and not avatar.sprite_frames.get_animation_loop(&"land")
		and avatar.animation == &"land"
		and avatar.is_playing()
	)


func play_if_available(animation: StringName, fallback: StringName = &"idle") -> void:
	var desired: StringName = animation
	
	if not has_animation(desired):
		desired = fallback
	
	if not has_animation(desired):
		desired = &"idle"
	
	if has_animation(desired) and avatar.animation != desired:
		avatar.play(desired)
	elif has_animation(desired) and avatar.sprite_frames.get_animation_loop(desired) and not avatar.is_playing():
		avatar.play(desired)


func play_idle() -> void:
	play_if_available(&"idle")


func update_animation(landed: bool) -> void:
	if not grounded:
		play_if_available(&"jump" if velocity.y < 0.0 else &"fall")
		return
	
	if landed and has_animation(&"land") and not avatar.sprite_frames.get_animation_loop(&"land"):
		avatar.play(&"land")
		avatar.set_frame_and_progress(0, 0.0)
		return
	
	if is_landing():
		return
	
	if absf(velocity.x) > walk_speed + 5.0:
		play_if_available(&"run", &"walk")
	elif absf(velocity.x) > 5.0:
		play_if_available(&"walk")
	else:
		play_idle()

#endregion
