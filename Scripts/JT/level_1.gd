extends Control

var tutorialDialogue: Array = [
	"Find the Shadower!",
	"Attack him by pressing 'E'."
]
var tutorialDialogueIndex = -1

func _ready():
	resume_tutorial()


func resume_tutorial():
	tutorialDialogueIndex += 1
	if tutorialDialogueIndex >= len(tutorialDialogue): return
	%Subtitles.show()
	%Subtitles.play_subtitles(tutorialDialogue[tutorialDialogueIndex])
	
