extends Node

signal settings_changed


#region Default Settings

const SETTINGS_PATH: String = "user://settings.cfg"

const DEFAULTS: Dictionary = {
	"audio": {
		"master_volume": 100,
		"music_volume": 70,
		"sound_effects_volume": 85,
		"ambience_volume": 80
	},
	"display": {
		"brightness": 100,
		"show_fps": false
	},
	"accessibility": {
		"screen_shake": true,
		"reduce_flashing": false,
		"subtitles": true
	}
}

#endregion


#region Audio Buses

const AUDIO_BUSES: Dictionary = {
	"master_volume": &"Master",
	"music_volume": &"Music",
	"sound_effects_volume": &"SFX",
	"ambience_volume": &"Ambience"
}

#endregion


var preferences: Dictionary = DEFAULTS.duplicate(true)

var save_timer := Timer.new()
var has_unsaved_changes: bool = false


#region Initialization


func _ready() -> void:
	save_timer.wait_time = 0.35
	save_timer.one_shot = true
	save_timer.process_mode = Node.PROCESS_MODE_ALWAYS
	
	add_child(save_timer)
	save_timer.timeout.connect(save_settings)
	
	load_settings()
	apply_audio_settings()
	
	settings_changed.connect(apply_audio_settings)

#endregion


#region Settings Access

func get_preference(section: String, key: String) -> Variant:
	if not is_valid_preference(section, key):
		push_warning("Unknown setting: %s/%s" % [section, key])
		return null
	
	return preferences[section][key]


func set_preference(section: String, key: String, value: Variant) -> void:
	if not is_valid_preference(section, key):
		push_warning("Unknown setting: %s/%s" % [section, key])
		return
	
	var normalized_value: Variant = normalize_preference(section, key, value)
	
	if preferences[section][key] == normalized_value:
		return
	
	preferences[section][key] = normalized_value
	
	request_save()
	settings_changed.emit()


func is_valid_preference(section: String, key: String) -> bool:
	return DEFAULTS.has(section) and DEFAULTS[section].has(key)

#endregion


#region Validation

func normalize_preference(section: String, key: String, value: Variant) -> Variant:
	var default_value: Variant = DEFAULTS[section][key]
	
	if typeof(default_value) == TYPE_BOOL:
		return value if typeof(value) == TYPE_BOOL else default_value
	
	if typeof(default_value) == TYPE_INT:
		if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
			return default_value
		
		var numeric_value: float = float(value)
		
		if not is_finite(numeric_value):
			return default_value
		
		if section == "audio":
			return roundi(clampf(numeric_value, 0.0, 100.0))
		
		if section == "display" and key == "brightness":
			return roundi(clampf(numeric_value, 75.0, 150.0) / 5.0) * 5
	
	return default_value

#endregion


#region Audio Settings

func apply_audio_settings() -> void:
	for key: String in AUDIO_BUSES:
		var bus_name: StringName = AUDIO_BUSES[key]
		var volume: int = int(get_preference("audio", key))
		
		set_audio_bus_volume(bus_name, volume)


func set_audio_bus_volume(bus_name: StringName, volume: int) -> void:
	var bus_index: int = AudioServer.get_bus_index(bus_name)
	
	if bus_index == -1:
		push_warning("Audio bus not found: %s" % bus_name)
		return
	
	var linear_volume: float = clampf(float(volume) / 100.0, 0.0, 1.0)
	
	# Keep zero volume fully muted without converting zero to decibels.
	AudioServer.set_bus_volume_db(bus_index, linear_to_db(maxf(linear_volume, 0.0001)))
	AudioServer.set_bus_mute(bus_index, linear_volume <= 0.0)

#endregion


#region Settings Persistence

func load_settings() -> void:
	preferences = DEFAULTS.duplicate(true)
	
	if not FileAccess.file_exists(SETTINGS_PATH):
		return
	
	var config := ConfigFile.new()
	var error: Error = config.load(SETTINGS_PATH)
	
	if error != OK:
		push_warning("Unable to load settings: %s" % error_string(error))
		return
	
	# Fall back to defaults when older files are missing newer settings.
	for section: String in DEFAULTS:
		for key: String in DEFAULTS[section]:
			var default_value: Variant = DEFAULTS[section][key]
			var saved_value: Variant = config.get_value(section, key, default_value)
			
			preferences[section][key] = normalize_preference(section, key, saved_value)


func request_save() -> void:
	has_unsaved_changes = true
	
	# Avoid writing to disk every frame while dragging a slider.
	save_timer.start()


func save_settings() -> Error:
	save_timer.stop()
	
	if not has_unsaved_changes:
		return OK
	
	var config := ConfigFile.new()
	
	for section: String in preferences:
		for key: String in preferences[section]:
			config.set_value(section, key, preferences[section][key])
	
	var error: Error = config.save(SETTINGS_PATH)
	
	if error != OK:
		push_warning("Unable to save settings: %s" % error_string(error))
		return error
	
	has_unsaved_changes = false
	
	return OK

#endregion


#region Restore Defaults

func reset_to_defaults() -> void:
	preferences = DEFAULTS.duplicate(true)
	
	request_save()
	settings_changed.emit()

#endregion
