extends Node

signal save_changed(story_id: StringName)


#region Constants

const SAVE_DIRECTORY: String = "user://saves/"
const SAVE_VERSION: int = 1

const STORY_FS: StringName = &"fs"
const STORY_JT: StringName = &"jt"

#endregion


#region Initialization

func _ready() -> void:
	var error: Error = ensure_save_directory()
	
	if error != OK:
		push_error("Could not create the save directory: " + str(error))


func ensure_save_directory() -> Error:
	if DirAccess.dir_exists_absolute(SAVE_DIRECTORY):
		return OK
	
	return DirAccess.make_dir_recursive_absolute(SAVE_DIRECTORY)

#endregion


#region Save Paths

func is_valid_story(story_id: StringName) -> bool:
	return story_id == STORY_FS or story_id == STORY_JT


func get_save_path(story_id: StringName) -> String:
	if not is_valid_story(story_id):
		return ""
	
	return SAVE_DIRECTORY + str(story_id) + "_save.json"

#endregion


#region Save Availability

func save_exists(story_id: StringName) -> bool:
	if not is_valid_story(story_id):
		return false
	
	return FileAccess.file_exists(get_save_path(story_id))


func has_save(story_id: StringName) -> bool:
	return not load_save(story_id).is_empty()


func has_any_save() -> bool:
	return has_save(STORY_FS) or has_save(STORY_JT)


func get_save_states() -> Dictionary:
	return {
		"fs": has_save(STORY_FS),
		"jt": has_save(STORY_JT)
	}

#endregion


#region Creating and Updating Saves

func create_save(story_id: StringName, progress: Dictionary = {}, overwrite: bool = false) -> Error:
	if not is_valid_story(story_id):
		return ERR_INVALID_PARAMETER
	
	# Even a damaged save shouldn't be replaced without permission.
	if save_exists(story_id) and not overwrite:
		return ERR_ALREADY_EXISTS
	
	var timestamp: String = Time.get_datetime_string_from_system(true)
	
	var save_data: Dictionary = {
		"version": SAVE_VERSION,
		"story_id": str(story_id),
		"created_at": timestamp,
		"updated_at": timestamp,
		"progress": progress
	}
	
	return write_save(story_id, save_data)


func update_save(story_id: StringName, progress: Dictionary) -> Error:
	if not is_valid_story(story_id):
		return ERR_INVALID_PARAMETER
	
	var save_data: Dictionary = load_save(story_id)
	
	if save_data.is_empty():
		return ERR_INVALID_DATA
	
	save_data["progress"] = progress
	save_data["updated_at"] = Time.get_datetime_string_from_system(true)
	
	return write_save(story_id, save_data)


func write_save(story_id: StringName, save_data: Dictionary) -> Error:
	if not validate_save(story_id, save_data):
		return ERR_INVALID_DATA
	
	var error: Error = ensure_save_directory()
	
	if error != OK:
		return error
	
	var save_path: String = get_save_path(story_id)
	var temp_path: String = save_path + ".tmp"
	
	# Write to a temporary file first so a failed write won't erase the existing save.
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	
	if file == null:
		return FileAccess.get_open_error()
	
	var written: bool = file.store_string(JSON.stringify(save_data, "\t"))
	
	file.flush()
	error = file.get_error()
	file.close()
	
	if not written or error != OK:
		DirAccess.remove_absolute(temp_path)
		return ERR_FILE_CANT_WRITE
	
	error = DirAccess.rename_absolute(temp_path, save_path)
	
	if error != OK:
		return error
	
	save_changed.emit(story_id)
	
	return OK

#endregion


#region Loading and Validation

func load_save(story_id: StringName) -> Dictionary:
	if not save_exists(story_id):
		return {}
	
	var file: FileAccess = FileAccess.open(get_save_path(story_id), FileAccess.READ)
	
	if file == null:
		return {}
	
	var file_content: String = file.get_as_text()
	file.close()
	
	var json := JSON.new()
	
	if json.parse(file_content) != OK:
		push_warning("Unable to read save data for " + str(story_id))
		return {}
	
	if not json.data is Dictionary:
		return {}
	
	var save_data: Dictionary = json.data
	
	if not validate_save(story_id, save_data):
		return {}
	
	return save_data


func validate_save(story_id: StringName, save_data: Dictionary) -> bool:
	if not is_valid_story(story_id):
		return false
	
	if save_data.get("version", -1) != SAVE_VERSION:
		return false
	
	if save_data.get("story_id", "") != str(story_id):
		return false
	
	if not save_data.get("progress") is Dictionary:
		return false
	
	if not save_data.get("created_at") is String:
		return false
	
	if not save_data.get("updated_at") is String:
		return false
	
	return true


func get_progress(story_id: StringName) -> Dictionary:
	var save_data: Dictionary = load_save(story_id)
	
	return save_data.get("progress", {})

#endregion


#region Deleting Saves

func delete_save(story_id: StringName) -> Error:
	if not is_valid_story(story_id):
		return ERR_INVALID_PARAMETER
	
	if not save_exists(story_id):
		return ERR_FILE_NOT_FOUND
	
	var error: Error = DirAccess.remove_absolute(get_save_path(story_id))
	
	if error == OK:
		save_changed.emit(story_id)
	
	return error

#endregion
