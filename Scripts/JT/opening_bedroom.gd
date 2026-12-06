extends Control

var openingDialogues : Array =[
	"Mom: Hey sweetheart, it is getting a bit late. Don't you think that it is time to go to bed?",
	"Josh: Mom, I don't want to!",
	"Mom: Sweetie, you got school tomorrow! Remember? You don't want to be tired on your first day of school?",
	"Josh: Okay, Mom! I am going to bed. I love you!",
	"Mom: I love you too, sweetie!",
	]
	
var tutorialDialogue : Array = [
	"Move Around By Click W and A.",
	"Interact with Object by pressing E",
	"Turn off the computer and go to sleep!"
]

var tutorialDialogueIndex = -1

func _ready():
	%Josh.sit_down()
	play_opening_scene()
	
# This will play the opening scene which includes
# the conversation between the mom and her son.
func play_opening_scene():
	await get_tree().create_timer(2.0).timeout
	%Door.play("Open Door")
	%Mom.show()
	await get_tree().create_timer(1.0).timeout
	%Josh.look_left()
	%Josh.play_idle()
	await play_opening_dialogues1()
	%Mom.hide()
	%Door.play("default")
	
	%Josh.stand_up()
	resume_tutorial()
		
	
func play_opening_dialogues1():
	%Subtitles.show()
	for dialogue in openingDialogues:
		%Subtitles.play_subtitles(dialogue)
		await get_tree().create_timer(3.0).timeout
	%Subtitles.hide()
	
func resume_tutorial():
	tutorialDialogueIndex += 1
	if tutorialDialogueIndex >= len(tutorialDialogue): return
	%Subtitles.show()
	%Subtitles.play_subtitles(tutorialDialogue[tutorialDialogueIndex])
	
	
