extends CharacterBody2D

@export var speed = 100

func get_input():
#	up and down are just filler values to get the walking working!
	var input_direction = Input.get_vector("Backward", "Forward", 
	"up", "down")
	#print("Input Direction: ", input_direction)
#	Change the direction that the character is facing.
	if input_direction.x < 0:
		%Josh.flip_h = true
		%Josh.play("Walking")
	elif input_direction.x > 0: 
		%Josh.flip_h = false
		%Josh.play("Walking")
	else:
		%Josh.play("Idle")
	velocity = input_direction * speed

func _physics_process(delta):
	get_input()
	move_and_slide()
