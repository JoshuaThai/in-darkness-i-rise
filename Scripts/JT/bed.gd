extends AnimatedSprite2D

func interact_with_object():
	if animation == "default":
		play("Sleeping In Bed")
		%Josh.sit_down()
		%Josh.global_position = %Bed.global_position
		%Josh.hide()
		%InteractLabel.hide()
