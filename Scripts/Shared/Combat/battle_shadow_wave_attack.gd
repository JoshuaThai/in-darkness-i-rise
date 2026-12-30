extends Node2D


#region Signals

signal wave_released
signal player_hit
signal attack_resolved(was_hit: bool)

#endregion


#region Configuration

@export_range(0.1, 3.0, 0.05) var windup_duration: float = 0.85
@export var wave_speed: float = 650.0
@export_range(0, 100, 1) var resolve_damage: int = 10
@export var spawn_offset: float = 108.0
@export var hitbox_size: Vector2 = Vector2(144.0, 44.0)
@export var arena_width: float = 1920.0

#endregion


#region State

enum State { IDLE, WINDUP, FLIGHT }

var state: State = State.IDLE
var direction: float = -1.0
var windup_remaining: float = 0.0
var floor_y: float = 768.0
var did_hit_player: bool = false

@onready var wave_sprite: Sprite2D = $WaveSprite

#endregion


#region Attack

func _ready() -> void:
	wave_sprite.hide()


func start_attack(enemy_x: float, surface_y: float, player_x: float) -> void:
	cancel_attack()
	
	# Lock the direction during windup. The wave cannot track the player.
	direction = -1.0 if player_x < enemy_x else 1.0
	floor_y = surface_y
	windup_remaining = windup_duration
	did_hit_player = false
	
	var half_height: float = 33.0
	
	if wave_sprite.texture != null:
		half_height = wave_sprite.texture.get_height() * absf(wave_sprite.scale.y) * 0.5
	
	wave_sprite.position = Vector2(
		enemy_x + direction * spawn_offset,
		floor_y - half_height
	)
	wave_sprite.flip_h = direction < 0.0
	state = State.WINDUP


func step(delta: float, player_hurtbox: Rect2) -> void:
	if state == State.IDLE:
		return
	
	if state == State.WINDUP:
		windup_remaining -= delta
		
		if windup_remaining <= 0.0:
			state = State.FLIGHT
			wave_sprite.show()
			wave_released.emit()
		
		return
	
	var old_x: float = wave_sprite.position.x
	wave_sprite.position.x += direction * maxf(wave_speed, 1.0) * delta
	
	# Check the entire distance traveled this tick, not only the final point.
	# This prevents a fast projectile from skipping over a hurtbox.
	var swept_hitbox := Rect2(
		Vector2(
			minf(old_x, wave_sprite.position.x) - hitbox_size.x * 0.5,
			floor_y - hitbox_size.y
		),
		Vector2(
			hitbox_size.x + absf(wave_sprite.position.x - old_x),
			hitbox_size.y
		)
	)
	
	if not did_hit_player and swept_hitbox.intersects(player_hurtbox):
		did_hit_player = true
		player_hit.emit()
	
	# Leave enough margin for the entire sprite to exit the arena.
	var exit_margin: float = 160.0
	
	if wave_sprite.texture != null:
		exit_margin = maxf(
			exit_margin,
			wave_sprite.texture.get_width() * absf(wave_sprite.scale.x) * 0.5
		)
	
	if wave_sprite.position.x < -exit_margin or wave_sprite.position.x > arena_width + exit_margin:
		var was_hit: bool = did_hit_player
		cancel_attack()
		attack_resolved.emit(was_hit)


func is_busy() -> bool:
	return state != State.IDLE


func cancel_attack() -> void:
	state = State.IDLE
	windup_remaining = 0.0
	wave_sprite.hide()

#endregion
