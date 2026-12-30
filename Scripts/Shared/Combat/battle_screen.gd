extends Control


#region Signals

signal retreat_requested
signal defeat_confirmed
signal phase_changed(enemy_turn: bool)
signal action_selected(action_name: StringName)

#endregion


#region Configuration

@export_range(0.5, 20.0, 0.1) var test_enemy_turn_duration: float = 4.0
@export_group("Battle Movement")
@export var battle_walk_speed: float = 375.0
@export var battle_sprint_speed: float = 750.0
@export var battle_acceleration: float = 3750.0
@export var battle_deceleration: float = 4500.0
@export var battle_jump_speed: float = 975.0
@export var battle_gravity: float = 2550.0
@export var battle_maximum_fall_speed: float = 1800.0
@export var battle_return_speed: float = 1100.0
@export var restrict_player_to_enemy_side: bool = true
@export_range(0.0, 500.0, 1.0) var enemy_side_clearance: float = 140.0
@export_group("")
@export var display_resolve: int = 100
@export var display_max_resolve: int = 100
@export_range(0.0, 1.0, 0.05) var guard_damage_reduction: float = 0.5

#endregion


#region State

enum Phase { PLAYER_TURN, ENEMY_TURN, FINISHED, RECOVERING, DEFEATED }

const BattlePlayerMovement = preload("res://Scripts/Shared/Combat/battle_player_movement.gd")
const ShadowWaveAttack = preload("res://Scripts/Shared/Combat/battle_shadow_wave_attack.gd")

const DESIGN_SIZE := Vector2(1920.0, 1080.0)
# Matches the standing position used in the approved battle HUD.
const FLOOR_SURFACE_Y: float = 768.0

const COMMANDS: Array[StringName] = [&"attack", &"abilities", &"guard", &"retreat"]
const DESCRIPTIONS: Array[String] = [
	"Attempt a weak punch.",
	"No abilities unlocked yet.",
	"Prepare to defend against the next attack.",
	"Return to exploration in this test."
]

var phase: Phase = Phase.PLAYER_TURN
var selected_index: int = 0
var remaining_enemy_time: float = 0.0
var active: bool = false
var command_buttons: Array[Button] = []
var title_font: Font
var body_font: Font
var live_environment: bool = false
var letterbox_bars: Array[ColorRect] = []
var player_movement: BattlePlayerMovement
var jump_was_down: bool = false
var maximum_resolve: int = 100
var current_resolve: int = 100
var guard_active: bool = false
var last_damage_taken: int = 0

@onready var design: Control = $Design
@onready var backdrop: TextureRect = $Design/Backdrop
@onready var player_avatar: AnimatedSprite2D = $Design/Stage/PlayerAvatar
@onready var enemy_avatar: AnimatedSprite2D = $Design/Stage/EnemyAvatar
@onready var shadow_wave_attack: ShadowWaveAttack = get_node_or_null("Design/Stage/ShadowWaveAttack") as ShadowWaveAttack
@onready var player_name: Label = $Design/HUD/PlayerName
@onready var enemy_name: Label = $Design/HUD/EnemyName
@onready var resolve_value: Label = $Design/HUD/ResolveValue
@onready var resolve_bar: ProgressBar = $Design/HUD/ResolveBar
@onready var enemy_bar: ProgressBar = $Design/HUD/EnemyBar
@onready var phase_label: Label = $Design/HUD/PhaseLabel
@onready var command_panel: Control = $Design/HUD/CommandPanel
@onready var defend_panel: Control = $Design/HUD/DefendPanel
@onready var description: Label = $Design/HUD/CommandPanel/Description
@onready var phase_progress: ProgressBar = $Design/HUD/DefendPanel/PhaseProgress

#endregion


#region Initialization

func _ready() -> void:
	# The battle presentation is independent of the paused exploration actors.
	process_mode = Node.PROCESS_MODE_ALWAYS
	command_buttons = [
		$Design/HUD/CommandPanel/Attack,
		$Design/HUD/CommandPanel/Abilities,
		$Design/HUD/CommandPanel/Guard,
		$Design/HUD/CommandPanel/Retreat
	]
	
	load_fonts()
	apply_styles()
	
	for index in command_buttons.size():
		command_buttons[index].pressed.connect(_on_command_pressed.bind(index))
	
	# Abilities should not be advertised before story progression unlocks them.
	# Keep the node for the future ability menu, but conceal its button and label.
	command_buttons[1].disabled = true
	command_buttons[1].hide()
	$Design/HUD/CommandPanel/AbilitiesSubtitle.hide()
	reflow_command_buttons()
	
	enemy_avatar.animation_finished.connect(_on_enemy_preview_animation_finished)
	
	if shadow_wave_attack != null:
		shadow_wave_attack.wave_released.connect(_on_wave_released)
		shadow_wave_attack.player_hit.connect(_on_wave_hit)
		shadow_wave_attack.attack_resolved.connect(_on_wave_resolved)
	resized.connect(fit_design)
	fit_design()
	set_physics_process(false)


func configure(
	enemy: CharacterBody2D,
	player: CharacterBody2D,
	enemy_first: bool,
	background: Texture2D
) -> void:
	player_name.text = str(player.name).capitalize()
	enemy_name.text = str(enemy.name).capitalize()
	backdrop.texture = background
	
	# Share the existing animation resources, not the exploration nodes.
	configure_avatar(player_avatar, player, 256.0, false)
	configure_avatar(enemy_avatar, enemy, 288.0, true)
	
	player_movement = BattlePlayerMovement.new()
	player_movement.walk_speed = maxf(battle_walk_speed, 1.0)
	player_movement.sprint_speed = maxf(battle_sprint_speed, player_movement.walk_speed)
	player_movement.acceleration = maxf(battle_acceleration, 1.0)
	player_movement.deceleration = maxf(battle_deceleration, 1.0)
	player_movement.jump_speed = maxf(battle_jump_speed, 1.0)
	player_movement.gravity = maxf(battle_gravity, 1.0)
	player_movement.maximum_fall_speed = maxf(battle_maximum_fall_speed, 1.0)
	player_movement.return_speed = maxf(battle_return_speed, 1.0)
	var right_limit: float = DESIGN_SIZE.x - 52.0

	if restrict_player_to_enemy_side:
		right_limit = minf(
			right_limit,
			enemy_avatar.position.x - enemy_side_clearance
		)

	player_movement.configure(player_avatar, 52.0, right_limit)
	
	maximum_resolve = maxi(display_max_resolve, 1)
	current_resolve = clampi(display_resolve, 0, maximum_resolve)
	guard_active = false
	last_damage_taken = 0
	refresh_resolve_display()
	enemy_bar.max_value = 100.0
	enemy_bar.value = 100.0
	
	if current_resolve == 0:
		enter_defeat()
		return
	
	if enemy_first:
		enter_enemy_turn()
	else:
		enter_player_turn()


func configure_live_environment(
	floor_texture: Texture2D,
	floor_scale: float,
	surface_row: int
) -> void:
	live_environment = true
	
	# The actual level renders behind this CanvasLayer; no screenshot, cloned
	# parallax environment, or fixed background image is used in live mode.
	$OuterBackground.hide()
	backdrop.hide()
	
	var safe_scale: float = maxf(floor_scale, 1.0)
	var safe_row: int = clampi(surface_row, 0, floor_texture.get_height() - 1)
	var tile_top: float = FLOOR_SURFACE_Y - float(safe_row) * safe_scale
	
	# Extend the solid base behind the tiled art to cover any exploration pits.
	var floor_base := ColorRect.new()
	floor_base.name = "BattleFloorBase"
	floor_base.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_base.color = Color("#191919")
	floor_base.position = Vector2(0.0, FLOOR_SURFACE_Y)
	floor_base.size = Vector2(DESIGN_SIZE.x, DESIGN_SIZE.y - FLOOR_SURFACE_Y)
	design.add_child(floor_base)
	design.move_child(floor_base, $Design/Stage.get_index())
	
	var floor_art := TextureRect.new()
	floor_art.name = "BattleFloorArt"
	floor_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	floor_art.texture = floor_texture
	floor_art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	floor_art.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	floor_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	floor_art.stretch_mode = TextureRect.STRETCH_TILE
	floor_art.position = Vector2(0.0, tile_top)
	floor_art.size = Vector2(DESIGN_SIZE.x / safe_scale, floor_texture.get_height())
	floor_art.scale = Vector2.ONE * safe_scale
	design.add_child(floor_art)
	design.move_child(floor_art, $Design/Stage.get_index())
	
	# A gentle top fade keeps the approved HUD readable on brighter backgrounds.
	var shade_gradient := Gradient.new()
	shade_gradient.colors = PackedColorArray([Color(0.035, 0.035, 0.035, 0.8), Color(0.035, 0.035, 0.035, 0.0)])
	var shade_texture := GradientTexture2D.new()
	shade_texture.gradient = shade_gradient
	shade_texture.fill_from = Vector2(0.0, 0.0)
	shade_texture.fill_to = Vector2(0.0, 1.0)
	var shade := TextureRect.new()
	shade.name = "HudShade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.texture = shade_texture
	shade.size = Vector2(DESIGN_SIZE.x, 310.0)
	design.add_child(shade)
	design.move_child(shade, $Design/HUD.get_index())
	
	# Non-16:9 windows keep black letterbox margins rather than exposing
	# unmasked pieces of the exploration terrain beside the battle stage.
	for index in 4:
		var bar := ColorRect.new()
		bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bar.color = Color("#080808")
		add_child(bar)
		letterbox_bars.append(bar)
	
	fit_design()


func activate() -> void:
	# Do not count down the first enemy turn until the fade has finished.
	active = true
	jump_was_down = jump_is_down()
	set_physics_process(phase != Phase.DEFEATED)
	
	if phase == Phase.ENEMY_TURN:
		play_enemy_preview()


func deactivate() -> void:
	if shadow_wave_attack != null:
		shadow_wave_attack.cancel_attack()
	active = false
	phase = Phase.FINISHED
	set_physics_process(false)
	
	for button in command_buttons:
		button.disabled = true


func fit_design() -> void:
	var ratio: float = minf(size.x / DESIGN_SIZE.x, size.y / DESIGN_SIZE.y)
	
	if ratio <= 0.0:
		return
	
	design.scale = Vector2.ONE * ratio
	design.position = (size - DESIGN_SIZE * ratio) * 0.5
	
	if live_environment and letterbox_bars.size() == 4:
		var margin: Vector2 = design.position.max(Vector2.ZERO)
		var frame: Vector2 = DESIGN_SIZE * ratio
		letterbox_bars[0].position = Vector2.ZERO
		letterbox_bars[0].size = Vector2(size.x, margin.y)
		letterbox_bars[1].position = Vector2(0.0, margin.y + frame.y)
		letterbox_bars[1].size = Vector2(size.x, margin.y)
		letterbox_bars[2].position = Vector2(0.0, margin.y)
		letterbox_bars[2].size = Vector2(margin.x, frame.y)
		letterbox_bars[3].position = Vector2(margin.x + frame.x, margin.y)
		letterbox_bars[3].size = Vector2(margin.x, frame.y)


func configure_avatar(
	target: AnimatedSprite2D,
	source: CharacterBody2D,
	canvas_height: float,
	faces_left: bool
) -> void:
	var sprite: AnimatedSprite2D = source.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	
	if sprite == null:
		var candidates: Array[Node] = source.find_children("*", "AnimatedSprite2D", true, false)
		
		if not candidates.is_empty():
			sprite = candidates[0] as AnimatedSprite2D
	
	if sprite == null or sprite.sprite_frames == null:
		push_warning("BattleScreen: No AnimatedSprite2D found on " + str(source.name))
		target.hide()
		return
	
	target.sprite_frames = sprite.sprite_frames
	target.flip_h = faces_left
	
	var idle_animation: StringName = &"idle"
	
	if not target.sprite_frames.has_animation(idle_animation) or target.sprite_frames.get_frame_count(idle_animation) == 0:
		var animations: PackedStringArray = target.sprite_frames.get_animation_names()
		
		for animation_name in animations:
			if target.sprite_frames.get_frame_count(animation_name) > 0:
				idle_animation = StringName(animation_name)
				break
	
	if not target.sprite_frames.has_animation(idle_animation) or target.sprite_frames.get_frame_count(idle_animation) == 0:
		target.hide()
		return
	
	var first_frame: Texture2D = target.sprite_frames.get_frame_texture(idle_animation, 0)
	
	if first_frame != null and first_frame.get_height() > 0:
		target.scale = Vector2.ONE * canvas_height / float(first_frame.get_height())
	
	target.play(idle_animation)

#endregion


#region Preview Turn Flow

func enter_player_turn() -> void:
	guard_active = false
	phase = Phase.PLAYER_TURN
	phase_label.text = "Your turn"
	command_panel.show()
	defend_panel.hide()
	selected_index = 0
	refresh_selection()
	play_idle(enemy_avatar)
	phase_changed.emit(false)


func enter_enemy_turn() -> void:
	last_damage_taken = 0
	phase_progress.show()
	phase = Phase.ENEMY_TURN
	phase_label.text = "Enemy turn"
	$Design/HUD/DefendPanel/Title.text = "Practice dodging"
	$Design/HUD/DefendPanel/Controls.text = "A / D  Move     W / Space  Jump     Shift  Sprint"
	jump_was_down = jump_is_down()
	
	if player_movement != null:
		player_movement.begin_defense()
	command_panel.hide()
	defend_panel.show()
	remaining_enemy_time = maxf(test_enemy_turn_duration, 0.1)
	phase_progress.max_value = remaining_enemy_time
	phase_progress.value = remaining_enemy_time
	
	if active:
		play_enemy_preview()
	
	phase_changed.emit(true)


func _physics_process(delta: float) -> void:
	if not active or player_movement == null:
		return
	
	if phase == Phase.RECOVERING:
		if player_movement.step_return(delta):
			enter_player_turn()
		
		return
	
	if phase != Phase.ENEMY_TURN:
		return
	
	var jump_down: bool = jump_is_down()
	var jump_pressed: bool = jump_down and not jump_was_down
	jump_was_down = jump_down
	
	player_movement.step(
		delta,
		battle_move_direction(),
		action_is_down(&"sprint"),
		jump_pressed
	)
	
	if shadow_wave_attack != null:
		shadow_wave_attack.step(delta, get_player_hurtbox())
	
	# Stop processing if the attack triggered defeat.
	if phase != Phase.ENEMY_TURN:
		return
	
	remaining_enemy_time = maxf(remaining_enemy_time - delta, 0.0)
	phase_progress.value = remaining_enemy_time
	
	var attack_busy: bool = shadow_wave_attack != null and shadow_wave_attack.is_busy()
	
	if remaining_enemy_time <= 0.0 and not attack_busy:
		begin_recovery()


func begin_recovery() -> void:
	# Enemy patterns will be finished before this state in the real battle.
	# Give Freddie time to land and walk back before showing commands again.
	phase = Phase.RECOVERING
	phase_label.text = "Preparing next turn"
	$Design/HUD/DefendPanel/Title.text = "Returning to position"
	$Design/HUD/DefendPanel/Controls.text = ""
	play_idle(enemy_avatar)
	player_movement.start_return()


func action_is_down(action: StringName) -> bool:
	return InputMap.has_action(action) and Input.is_action_pressed(action)


func jump_is_down() -> bool:
	if InputMap.has_action(&"jump"):
		return Input.is_action_pressed(&"jump")
	
	return action_is_down(&"ui_accept")


func battle_move_direction() -> float:
	if InputMap.has_action(&"move_left") and InputMap.has_action(&"move_right"):
		return Input.get_axis(&"move_left", &"move_right")
	
	return Input.get_axis(&"ui_left", &"ui_right")


func play_enemy_preview() -> void:
	if shadow_wave_attack != null:
		$Design/HUD/DefendPanel/Title.text = "Guarding — Shadow Wave incoming" if guard_active else "Shadow Wave incoming"
		shadow_wave_attack.start_attack(
			enemy_avatar.position.x,
			FLOOR_SURFACE_Y,
			player_movement.position.x
		)
		enemy_avatar.flip_h = shadow_wave_attack.direction < 0.0
	
	if enemy_avatar.sprite_frames == null:
		return
	
	if enemy_avatar.sprite_frames.has_animation(&"attack_windup"):
		enemy_avatar.play(&"attack_windup")


func _on_enemy_preview_animation_finished() -> void:
	if not active or phase != Phase.ENEMY_TURN:
		return
	
	# The projectile controls when the attack is released.
	if shadow_wave_attack != null:
		if enemy_avatar.animation == &"attack_windup" and shadow_wave_attack.state == shadow_wave_attack.State.WINDUP:
			return
		
		play_idle(enemy_avatar)
		return
	
	if enemy_avatar.animation == &"attack_windup":
		if enemy_avatar.sprite_frames.has_animation(&"attack_lunge"):
			enemy_avatar.play(&"attack_lunge")
			return
	
	play_idle(enemy_avatar)

func get_player_hurtbox() -> Rect2:
	# Ignore the scarf and transparent parts of the sprite.
	var feet_y: float = FLOOR_SURFACE_Y + player_movement.position.y - player_movement.home_position.y
	var body_x: float = player_movement.position.x + (-20.0 if player_avatar.flip_h else 20.0)
	
	return Rect2(
		Vector2(body_x - 34.0, feet_y - 195.0),
		Vector2(68.0, 195.0)
	)


func _on_wave_released() -> void:
	$Design/HUD/DefendPanel/Title.text = "Guarding — Jump over the wave" if guard_active else "Jump over the wave"
	
	if enemy_avatar.sprite_frames != null and enemy_avatar.sprite_frames.has_animation(&"attack_lunge"):
		enemy_avatar.play(&"attack_lunge")
	else:
		play_idle(enemy_avatar)


func _on_wave_hit() -> void:
	if phase != Phase.ENEMY_TURN:
		return
	
	var damage: int = maxi(shadow_wave_attack.resolve_damage, 0)
	
	if guard_active:
		var reduction: float = clampf(guard_damage_reduction, 0.0, 1.0)
		damage = ceili(float(damage) * (1.0 - reduction))
	
	last_damage_taken = mini(damage, current_resolve)
	current_resolve -= last_damage_taken
	refresh_resolve_display()
	
	if current_resolve == 0:
		enter_defeat()
		return
	
	show_wave_hit_feedback()


func _on_wave_resolved(was_hit: bool) -> void:
	if phase != Phase.ENEMY_TURN:
		return
	
	if was_hit:
		show_wave_hit_feedback()
	else:
		$Design/HUD/DefendPanel/Title.text = "Dodged!"


func show_wave_hit_feedback() -> void:
	var prefix: String = "Guarded!" if guard_active else "Hit!"
	$Design/HUD/DefendPanel/Title.text = "%s -%d Resolve" % [prefix, last_damage_taken]


func refresh_resolve_display() -> void:
	resolve_bar.max_value = maximum_resolve
	resolve_bar.value = current_resolve
	resolve_value.text = "%d / %d" % [current_resolve, maximum_resolve]


func enter_defeat() -> void:
	phase = Phase.DEFEATED
	guard_active = false
	remaining_enemy_time = 0.0
	set_physics_process(false)
	
	if shadow_wave_attack != null:
		shadow_wave_attack.cancel_attack()
	
	player_avatar.pause()
	play_idle(enemy_avatar)
	command_panel.hide()
	defend_panel.show()
	phase_progress.hide()
	phase_label.text = "Defeated"
	$Design/HUD/DefendPanel/Title.text = "Resolve depleted"
	$Design/HUD/DefendPanel/Controls.text = "E / Enter  Return to exploration"

func play_idle(sprite: AnimatedSprite2D) -> void:
	if sprite.sprite_frames != null and sprite.sprite_frames.has_animation(&"idle"):
		sprite.play(&"idle")


#endregion


#region Command Selection

func _unhandled_input(event: InputEvent) -> void:
	if not active:
		return
	
	if phase == Phase.DEFEATED:
		if action_pressed(event, &"interact") or action_pressed(event, &"ui_accept"):
			get_viewport().set_input_as_handled()
			deactivate()
			defeat_confirmed.emit()
		
		return
	
	if phase != Phase.PLAYER_TURN:
		return
	
	if action_pressed(event, &"move_left") or action_pressed(event, &"ui_left"):
		move_selection(-1)
	elif action_pressed(event, &"move_right") or action_pressed(event, &"ui_right"):
		move_selection(1)
	elif action_pressed(event, &"interact") or action_pressed(event, &"ui_accept"):
		confirm_selection()
	else:
		return
	
	get_viewport().set_input_as_handled()


func action_pressed(event: InputEvent, action: StringName) -> bool:
	return InputMap.has_action(action) and event.is_action_pressed(action)


func reflow_command_buttons() -> void:
	# Fit only the locally visible buttons. This also supports restoring the
	# fourth slot later when an ability is genuinely unlocked.
	var visible_buttons: Array[Button] = []
	
	for button in command_buttons:
		if button.visible:
			visible_buttons.append(button)
	
	if visible_buttons.is_empty():
		return
	
	var left: float = 82.0
	var right: float = 1832.0
	var gap: float = 10.0
	var width: float = (right - left - gap * (visible_buttons.size() - 1)) / float(visible_buttons.size())
	
	for index in visible_buttons.size():
		var button: Button = visible_buttons[index]
		button.position.x = left + index * (width + gap)
		button.size.x = width
	
	# Keep the "Unarmed" subtitle aligned with the resized Attack button.
	var attack_subtitle: Label = $Design/HUD/CommandPanel/AttackSubtitle
	attack_subtitle.position.x = command_buttons[0].position.x
	attack_subtitle.size.x = command_buttons[0].size.x
	
	# This label is hidden for now. Align it too for future ability unlocks.
	var abilities_subtitle: Label = $Design/HUD/CommandPanel/AbilitiesSubtitle
	abilities_subtitle.position.x = command_buttons[1].position.x
	abilities_subtitle.size.x = command_buttons[1].size.x
	refresh_selection()


func can_select_command(index: int) -> bool:
	return (
		index >= 0 and index < command_buttons.size()
		and command_buttons[index].visible
		and not command_buttons[index].disabled
	)


func move_selection(step: int) -> void:
	for i in command_buttons.size():
		selected_index = posmod(selected_index + step, command_buttons.size())
		
		if can_select_command(selected_index):
			break
	
	refresh_selection()


func _on_command_pressed(index: int) -> void:
	if not active or phase != Phase.PLAYER_TURN or not can_select_command(index):
		return
	
	selected_index = index
	refresh_selection()
	confirm_selection()


func confirm_selection() -> void:
	if not active or phase != Phase.PLAYER_TURN or not can_select_command(selected_index):
		return
	
	var command: StringName = COMMANDS[selected_index]
	action_selected.emit(command)
	
	if command == &"retreat":
		deactivate()
		retreat_requested.emit()
		return
	
	# Guard lasts for the following enemy turn only.
	guard_active = command == &"guard"
	enter_enemy_turn()


func refresh_selection() -> void:
	for index in command_buttons.size():
		var button: Button = command_buttons[index]
		var selected: bool = index == selected_index
		
		button.add_theme_stylebox_override("normal", command_style(selected))
		button.add_theme_stylebox_override("hover", command_style(true))
		button.add_theme_stylebox_override("pressed", command_style(true))
		button.add_theme_stylebox_override("disabled", command_style(false))
	
	description.text = DESCRIPTIONS[selected_index]
	$Design/HUD/CommandPanel/SelectionMarker.position.x = command_buttons[selected_index].position.x + 22.0

#endregion


#region Appearance

func load_fonts() -> void:
	var font_path: String = "res://Assets/Shared/Fonts/EBGaramond-Medium.ttf"
	
	if ResourceLoader.exists(font_path):
		title_font = load(font_path) as Font
	else:
		var fallback := SystemFont.new()
		fallback.font_names = PackedStringArray(["Georgia", "Times New Roman", "Liberation Serif"])
		title_font = fallback
	
	body_font = ThemeDB.fallback_font


func apply_styles() -> void:
	for label in [player_name, enemy_name, phase_label, description, $Design/HUD/DefendPanel/Title]:
		label.add_theme_font_override("font", title_font)
	
	for button in command_buttons:
		button.add_theme_font_override("font", title_font)
		button.add_theme_color_override("font_color", Color("#ededed"))
		button.add_theme_color_override("font_hover_color", Color("#ffffff"))
		button.add_theme_color_override("font_disabled_color", Color("#858585"))
		button.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	
	apply_bar_style(resolve_bar, Color("#e8e8e8"))
	apply_bar_style(enemy_bar, Color("#bdbdbd"))
	apply_bar_style(phase_progress, Color("#aeaeae"))


func command_style(selected: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = Color("#353535") if selected else Color(0.0, 0.0, 0.0, 0.0)
	style.border_color = Color("#b7b7b7")
	style.set_border_width_all(1 if selected else 0)
	style.content_margin_bottom = 25.0
	style.content_margin_top = 3.0
	return style


func apply_bar_style(bar: ProgressBar, fill_color: Color) -> void:
	var segment := StyleBoxFlat.new()
	segment.bg_color = fill_color
	
	var background := StyleBoxFlat.new()
	background.bg_color = Color("#424242")
	
	bar.add_theme_stylebox_override("fill", segment)
	bar.add_theme_stylebox_override("background", background)

#endregion
