extends CanvasLayer


#region References

@onready var back_buffer_copy: BackBufferCopy = $BackBufferCopy
@onready var brightness_overlay: ColorRect = $BrightnessOverlay
@onready var brightness_material: ShaderMaterial = brightness_overlay.material as ShaderMaterial

#endregion


#region Initialization

func _ready() -> void:
	SettingsManager.settings_changed.connect(apply_brightness)
	
	apply_brightness()

#endregion


#region Brightness

func apply_brightness() -> void:
	var brightness: int = int(SettingsManager.get_preference("display", "brightness"))
	var enabled: bool = brightness != 100
	
	brightness_material.set_shader_parameter("brightness", float(brightness) / 100.0)
	
	# Skip the screen copy and shader pass at the original brightness.
	back_buffer_copy.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT if enabled else BackBufferCopy.COPY_MODE_DISABLED
	brightness_overlay.visible = enabled

#endregion
