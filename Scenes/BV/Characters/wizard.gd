extends CharacterBody2D

# Feedback: 
# You need to refer to the exact node name for this variable
# to work
@onready var dialogue = $InGameCinematics

const SPEED =  0

var is_interacting = false

var player
var player_in_chat_zone = false

func _ready() -> void:	
	pass	
	
func _process(delta):
	$AnimatedSprite2D.play("Wizard default")
	if Input.is_action_just_pressed("interact"):
		if player_in_chat_zone and not is_interacting:
			is_interacting = true
			await play_dialogue()
			is_interacting = false
			
	

func _on_chat_detection_body_entered(body: Node2D) -> void:
	if body.has_method("player"):
		player = body
		player_in_chat_zone = true


func _on_chat_detection_body_exited(body: Node2D) -> void:
	if body.has_method("player"):
		player = body
		player_in_chat_zone = false
func play_dialogue() -> void:
#	Feedback: Pay attention to the method you call.
# Do not pass values to parameters that don't exist
	#await dialogue.begin_cinematic(false)
	await dialogue.begin_cinematic()
	
# Feedback: Same advice as above. Also make sure to pass values
# to all required parameters.
	#await dialogue.play_line("This is a test")
	#await dialogue.play_line("I am testing")
	await dialogue.play_line("Wizard", "This is a test")
	await dialogue.play_line("Wizard", "I am testing")
	await dialogue.end_cinematic()
