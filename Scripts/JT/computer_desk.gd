extends AnimatedSprite2D

func interact_with_object():
	if animation == "default":
		play("Off")
	else:
		play("default")
