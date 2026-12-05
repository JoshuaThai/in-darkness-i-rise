extends CharacterBody2D

@export var speed = 100
@export var jump_velocity: float = -450.0
@export var gravity: float = 980.0

var sitting = false

func sit_down():
	sitting = true

func get_input(delta):
	if sitting: return
	var input_direction = Input.get_axis("Backward", "Forward")
	print("Input Direction: ", input_direction)
#	Change the direction that the character is facing.
	if input_direction< 0:
		%Josh.flip_h = true
		%Josh.play("Walking")
	elif input_direction > 0: 
		%Josh.flip_h = false
		%Josh.play("Walking")
	else:
		%Josh.play("Idle")
		
	print("On Floor: ", is_on_floor())
	if not is_on_floor():
		velocity.y += gravity * delta
		
	velocity.x = input_direction * speed

func _physics_process(delta):
	get_input(delta)
	move_and_slide()
