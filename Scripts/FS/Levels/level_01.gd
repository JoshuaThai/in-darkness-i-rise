extends Node2D

@export var fall_boundary: float = 1200.0

@onready var freddie: CharacterBody2D = $Freddie
@onready var spawn_point: Marker2D = $SpawnPoint


func _ready() -> void:
	respawn_player()


func _physics_process(_delta: float) -> void:
	if freddie.global_position.y > fall_boundary:
		respawn_player()


func respawn_player() -> void:
	freddie.velocity = Vector2.ZERO
	freddie.global_position = spawn_point.global_position
