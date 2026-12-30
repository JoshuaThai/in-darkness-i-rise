extends CanvasLayer


#region Signals

signal battle_started(enemy: CharacterBody2D, player: CharacterBody2D, enemy_has_initiative: bool)
signal battle_finished(enemy: CharacterBody2D, player: CharacterBody2D)

#endregion


#region Configuration

@export var enemies_root: Node
@export_range(0.0, 2.0, 0.05) var fade_in_duration: float = 0.35
@export_range(0.0, 2.0, 0.05) var fade_out_duration: float = 0.4
@export var show_test_screen: bool = true
@export var battle_screen_scene: PackedScene
# Optional static backdrop for custom boss arenas or an unconfigured level.
@export var battle_background: Texture2D
@export_group("Live Environment")
@export var use_live_background: bool = true
@export var live_background_root: Node
@export var exploration_visuals_to_hide: Array[Node] = []
@export var animated_background_extras: Array[Node] = []
@export var battle_floor_texture: Texture2D
@export_range(1.0, 8.0, 0.25) var battle_floor_scale: float = 3.0
@export_range(0, 256, 1) var battle_floor_surface_row: int = 24
@export_group("")
@export_range(0.0, 2.0, 0.05) var battle_reveal_duration: float = 0.35

#endregion


#region State

enum State { EXPLORATION, ENTERING, BATTLE, EXITING }

var state: State = State.EXPLORATION
var active_enemy: CharacterBody2D
var active_player: CharacterBody2D
var enemy_has_initiative: bool = false
var owns_tree_pause: bool = false
var active_battle_screen: Control

# Remember local visibility and process modes, including nodes that were hidden
# before the encounter. Never free, move or reparent exploration nodes.
var hidden_visuals: Dictionary = {}
var background_process_modes: Dictionary = {}
var live_environment_active: bool = false

@onready var interface_root: Control = $Interface
@onready var fade_overlay: ColorRect = $Interface/FadeOverlay
@onready var test_screen: Control = $Interface/TestScreen
@onready var enemy_label: Label = $Interface/TestScreen/Content/EnemyLabel
@onready var initiative_label: Label = $Interface/TestScreen/Content/InitiativeLabel
@onready var return_button: Button = $Interface/TestScreen/Content/ReturnButton

#endregion


#region Initialization

func _ready() -> void:
	# This controller must keep running while the exploration scene is paused.
	process_mode = Node.PROCESS_MODE_ALWAYS
	
	interface_root.hide()
	test_screen.hide()
	fade_overlay.modulate.a = 0.0
	
	return_button.pressed.connect(_on_return_button_pressed)
	
	if not is_instance_valid(enemies_root):
		push_warning("BattleController: Assign the level's Enemies node in the Inspector.")
		return
	
	register_enemy_branch(enemies_root)
	get_tree().node_added.connect(_on_node_added)


func register_enemy_branch(node: Node) -> void:
	register_enemy(node)
	
	for child in node.get_children():
		register_enemy_branch(child)


func register_enemy(enemy: Node) -> void:
	if not is_instance_valid(enemy) or not enemy.has_signal("encounter_requested"):
		return
	
	if not enemy.is_connected("encounter_requested", _on_encounter_requested):
		enemy.connect("encounter_requested", _on_encounter_requested)


func _on_node_added(node: Node) -> void:
	if is_instance_valid(enemies_root) and enemies_root.is_ancestor_of(node):
		register_enemy(node)
		
		if live_environment_active:
			hide_visual_branch(node)

#endregion


#region Battle Entry

func _on_encounter_requested(
	enemy: CharacterBody2D,
	player: CharacterBody2D,
	enemy_first: bool
) -> void:
	if state != State.EXPLORATION:
		# A second enemy must not replace an encounter already in progress.
		if enemy != active_enemy:
			release_enemy(enemy)
		
		return
	
	if not is_instance_valid(enemy):
		return
	
	if not is_instance_valid(player) or not player.is_in_group("player"):
		release_enemy(enemy)
		return
	
	# Do not interrupt dialogue, an entrance cinematic, or an existing pause.
	if get_tree().paused or not player.is_physics_processing():
		release_enemy(enemy)
		return
	
	state = State.ENTERING
	active_enemy = enemy
	active_player = player
	enemy_has_initiative = enemy_first
	
	# Keep the level loaded, including its gates, puzzles, camera and enemies.
	# Do not modify the player's position or overwrite their dialogue lock.
	owns_tree_pause = true
	get_tree().paused = true
	
	interface_root.show()
	test_screen.hide()
	interface_root.move_child(fade_overlay, 0)
	fade_overlay.show()
	fade_overlay.modulate.a = 0.0
	
	await fade_screen(1.0, fade_in_duration)
	
	if not is_instance_valid(active_enemy) or not is_instance_valid(active_player):
		state = State.BATTLE
		finish_battle()
		return
	
	if create_battle_presentation():
		# Reveal the staged combat scene from black.
		interface_root.move_child(fade_overlay, interface_root.get_child_count() - 1)
		await fade_screen(0.0, battle_reveal_duration)
		fade_overlay.hide()
		
		state = State.BATTLE
		active_battle_screen.call("activate")
	else:
		state = State.BATTLE
		
		if show_test_screen:
			show_encounter_test()
	
	battle_started.emit(active_enemy, active_player, enemy_has_initiative)


func create_battle_presentation() -> bool:
	if battle_screen_scene == null:
		return false
	
	var instance: Node = battle_screen_scene.instantiate()
	
	if not instance is Control:
		push_warning("BattleController: Battle Screen Scene must have a Control root.")
		instance.free()
		return false
	
	if not instance.has_method("configure") or not instance.has_method("activate") or not instance.has_method("deactivate") or not instance.has_signal("retreat_requested"):
		push_warning("BattleController: The battle screen does not have the required interface.")
		instance.free()
		return false
	
	active_battle_screen = instance as Control
	interface_root.add_child(active_battle_screen)
	active_battle_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	active_battle_screen.connect("retreat_requested", finish_battle)
	
	if active_battle_screen.has_signal("defeat_confirmed"):
		active_battle_screen.connect("defeat_confirmed", finish_battle)
	
	# Set up the HUD and independent combat avatars first.
	active_battle_screen.call(
		"configure",
		active_enemy,
		active_player,
		enemy_has_initiative,
		battle_background
	)
	
	if use_live_background and active_battle_screen.has_method("configure_live_environment"):
		if can_use_live_environment():
			prepare_live_environment()
			active_battle_screen.call(
				"configure_live_environment",
				battle_floor_texture,
				battle_floor_scale,
				battle_floor_surface_row
			)
		else:
			push_warning("BattleController: Live environment not configured safely. Using the optional static backdrop.")
	
	return true


func show_encounter_test() -> void:
	enemy_label.text = str(active_enemy.name).replace("_", " ").capitalize()
	initiative_label.text = "Enemy attacks first" if enemy_has_initiative else "Player attacks first"
	
	test_screen.show()
	return_button.disabled = false
	return_button.grab_focus()

#endregion


#region Live Environment

func nodes_overlap(first: Node, second: Node) -> bool:
	return (
		first == second
		or first.is_ancestor_of(second)
		or second.is_ancestor_of(first)
	)


func can_use_live_environment() -> bool:
	if not is_instance_valid(live_background_root) or battle_floor_texture == null:
		return false
	
	if not live_background_root.is_inside_tree() or nodes_overlap(live_background_root, self):
		return false
	
	var gameplay_roots: Array[Node] = [active_player, active_enemy, enemies_root]
	gameplay_roots.append_array(exploration_visuals_to_hide)
	
	for node in gameplay_roots:
		if not is_instance_valid(node):
			continue
		
		# Do not hide a parent of the background, the battle controller,
		# or anything inside the live background itself.
		if nodes_overlap(node, live_background_root) or nodes_overlap(node, self):
			return false
		
		for extra in animated_background_extras:
			if is_instance_valid(extra) and nodes_overlap(node, extra):
				return false
	
	for extra in animated_background_extras:
		if is_instance_valid(extra) and nodes_overlap(extra, self):
			return false
	
	return true


func prepare_live_environment() -> void:
	live_environment_active = true
	
	# Keep only explicitly configured cosmetic branches running while the
	# exploration scene remains paused. Parallax position stays with the camera.
	enable_background_processing(live_background_root)
	
	for extra in animated_background_extras:
		enable_background_processing(extra)
	
	# Existing exploration actors stay in the same location with collisions,
	# velocities and scripts unchanged. Only their visuals are hidden.
	hide_visual_branch(active_player)
	hide_visual_branch(enemies_root)
	hide_visual_branch(active_enemy)
	
	for node in exploration_visuals_to_hide:
		hide_visual_branch(node)


func enable_background_processing(node: Node) -> void:
	if not is_instance_valid(node) or background_process_modes.has(node):
		return
	
	background_process_modes[node] = node.process_mode
	node.process_mode = Node.PROCESS_MODE_ALWAYS


func hide_visual_branch(node: Node) -> void:
	if not is_instance_valid(node):
		return
	
	# Recurse through plain Node containers as well. Preserve local visibility
	# for every CanvasItem and CanvasLayer, not just visibility in the tree.
	if node is CanvasItem or node is CanvasLayer:
		if not hidden_visuals.has(node):
			hidden_visuals[node] = node.visible
			node.hide()
	
	for child in node.get_children():
		hide_visual_branch(child)


func restore_live_environment() -> void:
	if not live_environment_active:
		return
	
	for node in hidden_visuals:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.visible = hidden_visuals[node]
	
	hidden_visuals.clear()
	
	for node in background_process_modes:
		if is_instance_valid(node) and not node.is_queued_for_deletion():
			node.process_mode = background_process_modes[node]
	
	background_process_modes.clear()
	live_environment_active = false

#endregion


#region Battle Exit

func finish_battle() -> void:
	if state != State.BATTLE:
		return
	
	state = State.EXITING
	return_button.disabled = true
	return_button.release_focus()
	test_screen.hide()
	
	if is_instance_valid(active_battle_screen):
		active_battle_screen.call("deactivate")
		interface_root.move_child(fade_overlay, interface_root.get_child_count() - 1)
		fade_overlay.show()
		fade_overlay.modulate.a = 0.0
		
		await fade_screen(1.0, fade_in_duration)
		
		active_battle_screen.hide()
		active_battle_screen.queue_free()
		active_battle_screen = null
	
	# Restore the exploration visuals behind the fully opaque fade.
	restore_live_environment()
	
	await fade_screen(0.0, fade_out_duration)
	
	var previous_enemy: CharacterBody2D = active_enemy if is_instance_valid(active_enemy) else null
	var previous_player: CharacterBody2D = active_player if is_instance_valid(active_player) else null
	
	# The surviving enemy enters its existing recovery state.
	release_enemy(previous_enemy)
	
	interface_root.hide()
	active_enemy = null
	active_player = null
	enemy_has_initiative = false
	state = State.EXPLORATION
	
	if owns_tree_pause:
		owns_tree_pause = false
		get_tree().paused = false
	
	battle_finished.emit(previous_enemy, previous_player)


func release_enemy(enemy: CharacterBody2D) -> void:
	if is_instance_valid(enemy) and not enemy.is_queued_for_deletion():
		if enemy.has_method("resume_after_encounter"):
			enemy.call("resume_after_encounter")


func _on_return_button_pressed() -> void:
	if state == State.BATTLE and show_test_screen:
		finish_battle()


func _unhandled_input(event: InputEvent) -> void:
	if state != State.BATTLE or not show_test_screen or is_instance_valid(active_battle_screen):
		return
	
	if InputMap.has_action(&"interact") and event.is_action_pressed(&"interact"):
		get_viewport().set_input_as_handled()
		finish_battle()

#endregion


#region Transition

func fade_screen(target_alpha: float, duration: float) -> void:
	if duration <= 0.0:
		fade_overlay.modulate.a = target_alpha
		return
	
	var tween: Tween = create_tween()
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(fade_overlay, "modulate:a", target_alpha, duration)
	
	await tween.finished


func _exit_tree() -> void:
	restore_live_environment()
	
	# Avoid leaving the whole game paused if this controller is removed.
	if owns_tree_pause:
		owns_tree_pause = false
		
		if is_instance_valid(active_enemy) and active_enemy.is_inside_tree():
			if active_enemy.has_method("resume_after_encounter"):
				active_enemy.call_deferred("resume_after_encounter")
		
		get_tree().paused = false

#endregion
