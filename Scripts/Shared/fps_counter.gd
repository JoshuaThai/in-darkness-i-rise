extends CanvasLayer


@onready var fps_label: Label = $FPSLabel

@export var update_interval: float = 0.25

var elapsed_time: float = 0.0


#region Initialization

func _ready() -> void:
	SettingsManager.settings_changed.connect(refresh_visibility)
	
	refresh_visibility()

#endregion


#region FPS Counter

func _process(delta: float) -> void:
	elapsed_time += delta
	
	if elapsed_time >= update_interval:
		elapsed_time = 0.0
		update_fps()


func update_fps() -> void:
	fps_label.text = "FPS: %d" % roundi(Engine.get_frames_per_second())


func refresh_visibility() -> void:
	var enabled: bool = bool(SettingsManager.get_preference("display", "show_fps"))
	
	fps_label.visible = enabled
	set_process(enabled)
	
	if enabled:
		elapsed_time = 0.0
		update_fps()

#endregion
