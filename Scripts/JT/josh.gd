extends CharacterBody2D

@export var speed = 100
@export var jump_velocity: float = -450.0
@export var gravity: float = 980.0

@onready var raycast = %RayCast2D

var sitting = false
var inTutorial = true
var tutorialIndex = 0
var last_collider = null

func sit_down():
	sitting = true
	
func stand_up():
	sitting = false
	
func look_left():
	%Josh.flip_h = true
	if raycast.target_position.x > 0:
		raycast.target_position.x *= -1
	
func look_right():
	%Josh.flip_h = false
	if raycast.target_position.x < 0:
		raycast.target_position.x *= -1

func play_idle():
	%Josh.play("Idle")

func get_input(delta):
	if sitting: return
	var input_direction = Input.get_axis("Backward", "Forward")
	print("Input Direction: ", input_direction)
#	Change the direction that the character is facing.
	if input_direction < 0:
		look_left()
		%Josh.play("Walking")
		if owner.tutorialDialogueIndex == 0:
			owner.resume_tutorial()
	elif input_direction > 0: 
		look_right()
		%Josh.play("Walking")
		if owner.tutorialDialogueIndex == 0:
			owner.resume_tutorial()
	else:
		%Josh.play("Idle")
		
	print("On Floor: ", is_on_floor())
	if not is_on_floor():
		velocity.y += gravity * delta
		
	velocity.x = input_direction * speed

func _input(event: InputEvent):
	#if not raycast.is_colliding():
		#%InteractLabel.hide()
	raycast.force_raycast_update()
	if raycast.is_colliding() and (not sitting and owner.tutorialDialogueIndex >= 1):
		var collidingObject = raycast.get_collider()
#		Will eventually all objects into a group to reduce
# hard-coding.
		#if collidingObject.name == "Computer":
			#%InteractLabel.show()
			#%InteractLabel.set_label("Interact With " + collidingObject.name)
		#for object in collidingObjects:
		if event.is_action_pressed("Interact"):
			collidingObject.get_parent().interact_with_object()
			if owner.tutorialDialogueIndex == 2:
				owner.resume_tutorial()
		last_collider = collidingObject
			
func _physics_process(delta):
	get_input(delta)
	raycast.force_raycast_update()
	if raycast.is_colliding() and (not sitting and owner.tutorialDialogueIndex >= 1):
		var collidingObject = raycast.get_collider()
#		Will eventually all objects into a group to reduce
# hard-coding.
		%InteractLabel.show()
		%InteractLabel.set_label("Interact With " + collidingObject.name)
	else:
		print("Hide interact label")
		%InteractLabel.hide()
	move_and_slide()
