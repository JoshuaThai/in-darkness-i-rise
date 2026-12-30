extends CharacterBody2D


const SPEED =  0

var is_interacting = false

var player
var player_in_chat_zone = false

func _ready() -> void:	
	pass	
	
func _process(delta):
	$AnimatedSprite2D.play("Wizard default")
	
	if Input.is_action_just_pressed("interact"):
		print("chatting with NPC")
		is_interacting = true
	

func _on_chat_detection_body_entered(body: Node2D) -> void:
	if body.has_method("player"):
		player = body
		player_in_chat_zone = true


func _on_chat_detection_body_exited(body: Node2D) -> void:
	if body.has_method("player"):
		player = body
		player_in_chat_zone = false
