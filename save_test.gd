extends Node


func _ready() -> void:
	if SaveManager.save_exists(&"fs") or SaveManager.save_exists(&"jt"):
		print("Test cancelled: existing saves found.")
		return
	
	print("=== SAVE SYSTEM TEST ===")
	
	print("Initial save states: ", SaveManager.get_save_states())
	
	print("Create FS: ", SaveManager.create_save(&"fs", {"chapter": 1}))
	print("Create JT: ", SaveManager.create_save(&"jt", {"chapter": 4}))
	
	print("Save states: ", SaveManager.get_save_states())
	
	print("Update FS: ", SaveManager.update_save(&"fs", {"chapter": 2}))
	
	print("FS progress: ", SaveManager.get_progress(&"fs"))
	print("JT progress: ", SaveManager.get_progress(&"jt"))
	
	var overwrite_error: Error = SaveManager.create_save(&"fs")
	print("Overwrite prevented: ", overwrite_error == ERR_ALREADY_EXISTS)
	
	print("Delete FS: ", SaveManager.delete_save(&"fs"))
	print("Remaining saves: ", SaveManager.get_save_states())
	
	print("Delete JT: ", SaveManager.delete_save(&"jt"))
	print("Final save states: ", SaveManager.get_save_states())
	
	print("=== TEST COMPLETE ===")
