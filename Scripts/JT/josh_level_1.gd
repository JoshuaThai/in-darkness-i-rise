extends CharacterBody2D

@export var speed = 200
@export var jump_velocity: float = -450.0
@export var gravity: float = 980.0

@onready var raycast = %RayCast2D
@onready var fadeScreen = %FadeScreen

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
	var input_direction = Input.get_axis("move_left", "move_right")
	print("Input Direction: ", input_direction)
#	Change the direction that the character is facing.
	if input_direction < 0:
		look_left()
		%Josh.play("Walking")
	elif input_direction > 0: 
		look_right()
		%Josh.play("Walking")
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
	if raycast.is_colliding() and not sitting:
		var collidingObject = raycast.get_collider()
#		Will eventually all objects into a group to reduce
# hard-coding.
		if collidingObject.name == "Shadower":
			%InteractLabel.show()
			%InteractLabel.set_label("Interact With " + collidingObject.name)
			if owner.tutorialDialogueIndex == 0:
				owner.resume_tutorial()
		#for object in collidingObjects:
		if event.is_action_pressed("interact"):
			collidingObject.interact_with_object()
			to_next_level()
			
		last_collider = collidingObject
		
func to_next_level():
	%Subtitles.hide()
	var tween = get_tree().create_tween()
	tween.tween_property(fadeScreen, "color:a", 1.0, 3.0)
	await tween.finished
	get_tree().change_scene_to_file("res://Scenes/MainMenu/main_menu.tscn")
		
			
func _physics_process(delta):
	get_input(delta)
	move_and_slide()
