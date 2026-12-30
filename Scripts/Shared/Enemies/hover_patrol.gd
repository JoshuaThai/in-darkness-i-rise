extends CharacterBody2D


#region Signals

signal player_detected(player: CharacterBody2D)
signal player_lost
signal encounter_requested(enemy: CharacterBody2D, player: CharacterBody2D, enemy_has_initiative: bool)

#endregion


#region Configuration

@export_group("Patrol")
@export var patrol_half_width: float = 180.0
@export var patrol_speed: float = 90.0
@export var acceleration: float = 240.0
@export var turn_pause: float = 0.8
@export var start_facing_left: bool = true
@export var patrol_animation: StringName = &"idle"

@export_group("Detection")
@export var detection_distance: float = 300.0
@export var close_detection_distance: float = 80.0
@export var vertical_detection_range: float = 180.0
@export var detection_time: float = 0.25
@export var lose_distance: float = 400.0
@export var lose_delay: float = 0.75
@export var alert_animation: StringName = &"alert"
@export var debug_detection: bool = true

@export_group("Pursuit")
@export var pursuit_speed: float = 350.0
@export var pursuit_acceleration: float = 1000.0
@export var pursuit_half_width: float = 300.0
@export var pursuit_stop_distance: float = 85.0
@export var return_speed: float = 150.0
@export var pursuit_animation: StringName = &"pursuit"

@export_group("Attack")
@export var attack_enabled: bool = true
@export var attack_start_distance: float = 95.0
@export var attack_start_vertical_range: float = 80.0
@export var attack_lunge_speed: float = 900.0
@export var encounter_horizontal_range: float = 42.0
@export var encounter_vertical_range: float = 70.0
@export var attack_recovery_duration: float = 0.9
@export var windup_animation: StringName = &"attack_windup"
@export var lunge_animation: StringName = &"attack_lunge"
@export var debug_encounters: bool = true

#endregion


#region State

enum State {
	PATROL,
	ALERT,
	PURSUIT,
	RETURN,
	WINDUP,
	LUNGE,
	RECOVERY,
	ENCOUNTER_PENDING
}

var state: State = State.PATROL
var patrol_center_x: float
var direction: float = 1.0
var waiting_at_edge: bool = false
var pause_remaining: float = 0.0
var detection_progress: float = 0.0
var lost_progress: float = 0.0
var attack_direction: float = 1.0
var recovery_remaining: float = 0.0
var attack_animations_ready: bool = false
var lunge_hit_registered: bool = false

@onready var animated_sprite: AnimatedSprite2D = $AnimatedSprite2D

#endregion


#region Initialization

func _ready() -> void:
	patrol_center_x = global_position.x
	direction = -1.0 if start_facing_left else 1.0
	update_facing()
	animated_sprite.animation_finished.connect(_on_animation_finished)
	attack_animations_ready = validate_attack_animations()
	play_animation(patrol_animation)

#endregion


#region Main Update

func _physics_process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as CharacterBody2D
	
	match state:
		State.PATROL:
			if can_detect_player(player):
				detection_progress += delta
				
				if detection_progress >= detection_time:
					enter_alert(player)
					return
			else:
				detection_progress = 0.0
			
			update_patrol(delta)
		
		State.ALERT:
			update_alert(player, delta)
		
		State.PURSUIT:
			update_pursuit(player, delta)
		
		State.RETURN:
			update_return(delta)
		
		State.WINDUP:
			update_windup(player)
		
		State.LUNGE:
			update_lunge(player, delta)
		
		State.RECOVERY:
			update_recovery(player, delta)
		
		State.ENCOUNTER_PENDING:
			velocity = Vector2.ZERO

#endregion


#region Detection

func is_player_in_territory(player: CharacterBody2D) -> bool:
	return (
		is_instance_valid(player)
		and absf(player.global_position.x - patrol_center_x)
		<= get_territory_half_width()
	)


func can_detect_player(player: CharacterBody2D) -> bool:
	if not is_player_in_territory(player):
		return false
	
	var offset: Vector2 = player.global_position - global_position
	
	if offset.length() <= close_detection_distance:
		return true
	
	return (
		absf(offset.y) <= vertical_detection_range
		and absf(offset.x) <= detection_distance
		and offset.x * direction > 0.0
	)


func can_track_player(player: CharacterBody2D) -> bool:
	if not is_player_in_territory(player):
		return false
	
	var offset: Vector2 = player.global_position - global_position
	
	return (
		absf(offset.x) <= lose_distance
		and absf(offset.y) <= vertical_detection_range
	)


func enter_alert(player: CharacterBody2D) -> void:
	state = State.ALERT
	velocity = Vector2.ZERO
	waiting_at_edge = false
	detection_progress = 0.0
	lost_progress = 0.0
	face_player(player)
	
	if debug_detection:
		print(name, ": Player detected!")
	
	if animated_sprite.sprite_frames.has_animation(alert_animation):
		animated_sprite.play(alert_animation)
	else:
		begin_pursuit()
	
	player_detected.emit(player)


func update_alert(player: CharacterBody2D, delta: float) -> void:
	velocity = Vector2.ZERO
	
	if can_track_player(player):
		lost_progress = 0.0
		face_player(player)
	else:
		lost_progress += delta
		
		if lost_progress >= lose_delay:
			begin_return()

#endregion


#region Pursuit

func begin_pursuit() -> void:
	state = State.PURSUIT
	velocity = Vector2.ZERO
	
	if debug_detection:
		print(name, ": Pursuing player!")


func update_pursuit(player: CharacterBody2D, delta: float) -> void:
	if not can_track_player(player):
		lost_progress += delta
		
		# Slow down when the player leaves detection range or territory.
		velocity.x = move_toward(
			velocity.x, 0.0, pursuit_acceleration * delta
		)
		move_in_territory(delta)
		update_pursuit_animation()
		
		if lost_progress >= lose_delay:
			begin_return()
		
		return
	
	lost_progress = 0.0
	face_player(player)
	
	var difference: float = player.global_position.x - global_position.x
	
	# At close range, telegraph an attack before committing to its direction.
	if can_start_attack(player):
		begin_windup(player)
		return
	
	# If the player is too high to attack, wait at the pursuit stop distance.
	if absf(difference) <= pursuit_stop_distance:
		velocity = Vector2.ZERO
		play_animation(patrol_animation)
		return
	
	var target_x: float = (
		player.global_position.x
		- signf(difference) * pursuit_stop_distance
	)
	
	move_toward_x(target_x, pursuit_speed, pursuit_acceleration, delta)
	update_pursuit_animation()


func update_pursuit_animation() -> void:
	if absf(velocity.x) > 5.0:
		play_animation(pursuit_animation)
	else:
		play_animation(patrol_animation)

#endregion


#region Attack

func validate_attack_animations() -> bool:
	if not attack_enabled:
		return false
	
	var frames: SpriteFrames = animated_sprite.sprite_frames
	
	if frames == null:
		push_warning("Shadower has no SpriteFrames resource.")
		return false
	
	for animation_name in [windup_animation, lunge_animation]:
		if not frames.has_animation(animation_name):
			push_warning("Missing attack animation: " + str(animation_name))
			return false
		
		if frames.get_animation_loop(animation_name):
			push_warning("Disable looping on: " + str(animation_name))
			return false
		
		if frames.get_frame_count(animation_name) != 6:
			push_warning("Expected six frames in: " + str(animation_name))
			return false
	
	return true


func can_start_attack(player: CharacterBody2D) -> bool:
	if not attack_animations_ready or not can_track_player(player):
		return false
	
	var offset: Vector2 = player.global_position - global_position
	var reach: float = maxf(attack_start_distance, pursuit_stop_distance)
	
	return (
		absf(offset.x) <= reach
		and absf(offset.y) <= attack_start_vertical_range
	)


func begin_windup(player: CharacterBody2D) -> void:
	state = State.WINDUP
	velocity = Vector2.ZERO
	
	var difference: float = player.global_position.x - global_position.x
	
	if absf(difference) > 0.5:
		direction = signf(difference)
		update_facing()
	
	# Lock the direction so the player can dodge instead of being tracked.
	attack_direction = direction
	
	animated_sprite.stop()
	animated_sprite.play(windup_animation)


func update_windup(player: CharacterBody2D) -> void:
	velocity = Vector2.ZERO
	
	if not is_instance_valid(player):
		begin_return()


func begin_lunge() -> void:
	state = State.LUNGE
	velocity = Vector2.ZERO
	lunge_hit_registered = false
	direction = attack_direction
	update_facing()
	
	animated_sprite.stop()
	animated_sprite.play(lunge_animation)


func update_lunge(player: CharacterBody2D, delta: float) -> void:
	var animation_frame: int = animated_sprite.frame
	var speed_multiplier: float = 0.0
	
	# Zero-based frame indices: frames 2-4 are the active attack.
	match animation_frame:
		1:
			speed_multiplier = 0.8
		
		2:
			speed_multiplier = 1.0
		
		3:
			speed_multiplier = 0.8
		
		4:
			speed_multiplier = 0.25
		
		_:
			speed_multiplier = 0.0
	
	var start_x: float = global_position.x
	velocity.x = attack_direction * attack_lunge_speed * speed_multiplier
	move_in_territory(delta)
	
	if not lunge_hit_registered and animation_frame >= 1 and animation_frame <= 3:
		if lunge_reaches_player(player, start_x, global_position.x):
			request_encounter(player, true)


func lunge_reaches_player(
	player: CharacterBody2D,
	start_x: float,
	end_x: float
) -> bool:
	if not is_player_in_territory(player):
		return false
	
	if absf(player.global_position.y - global_position.y) > encounter_vertical_range:
		return false
	
	# Sweep the horizontal distance traveled this physics step. This prevents
	# a fast lunge from skipping over the player between physics updates.
	var before: float = (player.global_position.x - start_x) * attack_direction
	var after: float = (player.global_position.x - end_x) * attack_direction
	
	return before >= 0.0 and after <= encounter_horizontal_range


func begin_recovery() -> void:
	state = State.RECOVERY
	velocity = Vector2.ZERO
	recovery_remaining = maxf(attack_recovery_duration, 0.0)
	play_animation(patrol_animation)


func update_recovery(player: CharacterBody2D, delta: float) -> void:
	velocity = Vector2.ZERO
	recovery_remaining = maxf(recovery_remaining - delta, 0.0)
	
	if recovery_remaining > 0.0:
		return
	
	if can_track_player(player):
		lost_progress = 0.0
		begin_pursuit()
	else:
		begin_return()

#endregion


#region Battle Encounter

func request_player_initiated_encounter(player: CharacterBody2D) -> bool:
	# Call this from Freddie's future attack hitbox when a strike connects.
	return request_encounter(player, false)


func request_encounter(
	player: CharacterBody2D,
	enemy_has_initiative: bool
) -> bool:
	if state == State.ENCOUNTER_PENDING:
		return false
		
	if state == State.LUNGE and lunge_hit_registered:
		return false
		
	if not is_instance_valid(player) or not player.is_in_group("player"):
		return false
		
	if debug_encounters:
		var first_turn: String = "Enemy" if enemy_has_initiative else "Player"
		print(name, ": Battle encounter requested! ", first_turn, " attacks first.")
		
	# A battle controller will take over once it is connected.
	var has_battle_controller: bool = not encounter_requested.get_connections().is_empty()
		
	if has_battle_controller:
		state = State.ENCOUNTER_PENDING
		velocity = Vector2.ZERO
		animated_sprite.pause()
		encounter_requested.emit(self, player, enemy_has_initiative)
		return true
		
	# Temporary test mode: log the encounter once and finish the lunge
	# instead of freezing exploration without a battle controller.
	if state == State.LUNGE and enemy_has_initiative:
		lunge_hit_registered = true
	else:
		begin_recovery()
		
	return true


func resume_after_encounter() -> void:
	# A future battle controller can call this if the enemy survives.
	if state == State.ENCOUNTER_PENDING:
		begin_recovery()

#endregion


#region Return to Patrol

func begin_return() -> void:
	state = State.RETURN
	velocity = Vector2.ZERO
	lost_progress = 0.0
	detection_progress = 0.0
	waiting_at_edge = false
	play_animation(patrol_animation)
	
	if debug_detection:
		print(name, ": Player lost. Returning to patrol.")
	
	player_lost.emit()


func update_return(delta: float) -> void:
	var difference: float = patrol_center_x - global_position.x
	
	if absf(difference) > 0.5:
		direction = signf(difference)
		update_facing()
	
	if move_toward_x(patrol_center_x, return_speed, acceleration, delta):
		state = State.PATROL

#endregion


#region Patrol

func update_patrol(delta: float) -> void:
	if waiting_at_edge:
		velocity = Vector2.ZERO
		pause_remaining = maxf(pause_remaining - delta, 0.0)
		
		if pause_remaining <= 0.0:
			waiting_at_edge = false
			direction *= -1.0
			update_facing()
		
		return
	
	var target_x: float = patrol_center_x + direction * patrol_half_width
	
	if move_toward_x(target_x, patrol_speed, acceleration, delta):
		waiting_at_edge = true
		pause_remaining = turn_pause

#endregion


#region Shared Movement

func get_territory_half_width() -> float:
	return maxf(pursuit_half_width, patrol_half_width)


func move_toward_x(
	target_x: float,
	speed: float,
	accel: float,
	delta: float
) -> bool:
	var difference: float = target_x - global_position.x
	var remaining: float = absf(difference)
	
	if remaining <= 0.5:
		global_position.x = target_x
		velocity = Vector2.ZERO
		return true
	
	var braking_speed: float = sqrt(2.0 * accel * remaining)
	var desired_velocity: float = signf(difference) * minf(speed, braking_speed)
	
	velocity.x = move_toward(velocity.x, desired_velocity, accel * delta)
	
	# Prevent overshooting the current movement target.
	if signf(velocity.x) == signf(difference):
		velocity.x = signf(difference) * minf(
			absf(velocity.x),
			remaining / delta
		)
	
	move_in_territory(delta)
	return false


func move_in_territory(delta: float) -> void:
	var half_width: float = get_territory_half_width()
	var left: float = patrol_center_x - half_width
	var right: float = patrol_center_x + half_width
	
	# Constrain each movement step to the allowed territory.
	velocity.x = clampf(
		velocity.x,
		(left - global_position.x) / delta,
		(right - global_position.x) / delta
	)
	velocity.y = 0.0
	move_and_slide()


func face_player(player: CharacterBody2D) -> void:
	var difference: float = player.global_position.x - global_position.x
	
	if absf(difference) > 8.0:
		direction = signf(difference)
		update_facing()


func update_facing() -> void:
	animated_sprite.flip_h = direction < 0.0

#endregion


#region Animation

func play_animation(animation_name: StringName) -> void:
	if not animated_sprite.sprite_frames.has_animation(animation_name):
		return
	
	if animated_sprite.animation != animation_name or not animated_sprite.is_playing():
		animated_sprite.play(animation_name)


func _on_animation_finished() -> void:
	match state:
		State.ALERT:
			if animated_sprite.animation == alert_animation:
				begin_pursuit()
		
		State.WINDUP:
			if animated_sprite.animation == windup_animation:
				begin_lunge()
		
		State.LUNGE:
			if animated_sprite.animation == lunge_animation:
				begin_recovery()

#endregion
