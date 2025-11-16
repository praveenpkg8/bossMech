extends Node

class_name CombatFeedbackService

@export var print_debug_events: bool = true
@export var shake_small: float = 2.0
@export var shake_medium: float = 4.0
@export var shake_large: float = 6.0
@export var shake_time: float = 0.1
@export var shake_damage_thresholds := {1: "small", 10: "medium", 20: "large"}
@export var flash_color: Color = Color(1, 1, 1, 0.18)
@export var flash_time: float = 0.08
@export var sfx_hit_small: AudioStream
@export var sfx_hit_medium: AudioStream
@export var sfx_hit_heavy: AudioStream
@export var sfx_parry: AudioStream
@export var sfx_hurt_player: AudioStream
@export var sfx_hurt_enemy: AudioStream
@export var enable_visual_feedback: bool = true
@export var sfx_bus_name: StringName = &"Master"

var _camera: Camera2D
var _shake_timer: float = 0.0
var _shake_intensity: float = 0.0
var _orig_cam_offset := Vector2.ZERO
var _flash_rect: ColorRect
var _flash_tween
var _sfx_player: AudioStreamPlayer
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if Engine.is_editor_hint():
		return
	var manager := get_node_or_null("/root/CombatManager")
	if manager:
		manager.hit_resolved.connect(_on_hit_resolved)
		manager.damage_applied.connect(_on_damage_applied)
	if enable_visual_feedback and not OS.has_feature("headless"):
		_prepare_flash_overlay()
	_prepare_sfx_player()
	_load_default_sfx()
	_rng.randomize()

func _physics_process(delta: float) -> void:
	if enable_visual_feedback and not OS.has_feature("headless"):
		if not _camera:
			_camera = _find_camera()
			if _camera:
				_orig_cam_offset = _camera.offset
		if _camera and _shake_timer > 0.0:
			_shake_timer = max(_shake_timer - delta, 0.0)
			_camera.offset = _orig_cam_offset + Vector2(randf_range(-_shake_intensity, _shake_intensity), randf_range(-_shake_intensity, _shake_intensity))
		elif _camera:
			_camera.offset = _orig_cam_offset

func _on_hit_resolved(hit_data: Dictionary) -> void:
	if not print_debug_events:
		return
	print_debug("Hit resolved: %s" % hit_data)
	_trigger_feedback(hit_data)

func _on_damage_applied(attacker: Node, target: Node, amount: int) -> void:
	if print_debug_events:
		print_debug("Damage applied -> attacker: %s target: %s amount: %d" % [attacker, target, amount])

func _trigger_feedback(hit_data: Dictionary) -> void:
	var attack_data: AttackData = hit_data.get("attack_data", null)
	var amount: int = hit_data.get("amount", 0)
	var target = hit_data.get("target", null)
	if attack_data and attack_data.feedback_id != StringName():
		var intensity := _intensity_for_feedback(attack_data.feedback_id, amount)
		_apply_camera_shake(intensity)
		_flash()
		_play_sfx_for_feedback(attack_data.feedback_id)
	else:
		_apply_camera_shake(_intensity_for_damage(amount))
		_flash()
		_play_sfx_for_damage(amount, target)

func _apply_camera_shake(intensity: float) -> void:
	if intensity <= 0.0:
		return
	_shake_intensity = intensity
	_shake_timer = shake_time

func _intensity_for_feedback(id: StringName, amount: int) -> float:
	match id:
		&"boss_slash_p1":
			return shake_small
		&"boss_slash_p2":
			return shake_medium
		&"boss_slash_p3":
			return shake_large
		_:
			return _intensity_for_damage(amount)

func _intensity_for_damage(amount: int) -> float:
	var selected := shake_small
	for threshold in shake_damage_thresholds.keys():
		if amount >= int(threshold):
			match String(shake_damage_thresholds[threshold]):
				"large":
					selected = shake_large
				"medium":
					selected = shake_medium
				_:
					selected = shake_small
		else:
			continue
	return selected

func _find_camera() -> Camera2D:
	if not get_tree().current_scene:
		return null
	return get_tree().current_scene.get_viewport().get_camera_2d()

func _prepare_flash_overlay() -> void:
	_flash_rect = ColorRect.new()
	_flash_rect.color = flash_color
	_flash_rect.size = get_viewport().size
	_flash_rect.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 100
	layer.add_child(_flash_rect)
	add_child(layer)

func _flash() -> void:
	if not enable_visual_feedback or OS.has_feature("headless"):
		return
	if not _flash_rect:
		return
	if _flash_tween:
		_flash_tween.kill()
	_flash_rect.visible = true
	_flash_rect.modulate = flash_color
	_flash_tween = get_tree().create_tween()
	_flash_tween.tween_property(_flash_rect, "modulate:a", 0.0, flash_time)
	_flash_tween.tween_callback(Callable(_flash_rect, "hide"))

func _prepare_sfx_player() -> void:
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = _resolve_sfx_bus()
	add_child(_sfx_player)

func _load_default_sfx() -> void:
	var defaults := {
		"hit_light": "res://assets/audio/hit_light.mp3",
		"hit_medium": "res://assets/audio/hit_medium.mp3",
		"hit_heavy": "res://assets/audio/hit_heavy.mp3",
		"parry": "res://assets/audio/parry.mp3",
		"hurt_player": "res://assets/audio/hurt_player.mp3",
		"hurt_enemy": "res://assets/audio/hurt_enemy.mp3"
	}
	if not sfx_hit_small:
		sfx_hit_small = _try_load_stream(defaults["hit_light"])
	if not sfx_hit_medium:
		sfx_hit_medium = _try_load_stream(defaults["hit_medium"])
	if not sfx_hit_heavy:
		sfx_hit_heavy = _try_load_stream(defaults["hit_heavy"])
	if not sfx_parry:
		sfx_parry = _try_load_stream(defaults["parry"])
	if not sfx_hurt_player:
		sfx_hurt_player = _try_load_stream(defaults["hurt_player"])
	if not sfx_hurt_enemy:
		sfx_hurt_enemy = _try_load_stream(defaults["hurt_enemy"])

func _try_load_stream(path: String) -> AudioStream:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is AudioStream:
			return res
	return null

func _resolve_sfx_bus() -> StringName:
	var name := sfx_bus_name
	if AudioServer.get_bus_index(name) == -1:
		return &"Master"
	return name

func _play_sfx(stream: AudioStream) -> void:
	if not stream or not _sfx_player:
		return
	_sfx_player.stop()
	_sfx_player.stream = stream
	_sfx_player.play()

func _play_sfx_for_feedback(id: StringName) -> void:
	match id:
		&"boss_slash_p1":
			_play_sfx(sfx_hit_small)
		&"boss_slash_p2":
			_play_sfx(sfx_hit_medium)
		&"boss_slash_p3":
			_play_sfx(sfx_hit_heavy)
		&"player_combo1", &"player_combo2", &"player_combo3":
			_play_sfx(sfx_hit_small)
		&"parry":
			_play_sfx(sfx_parry)
		_:
			pass

func _play_sfx_for_damage(amount: int, target: Node) -> void:
	if target and target.is_in_group("player"):
		_play_sfx(sfx_hurt_player if sfx_hurt_player else sfx_hit_medium)
	elif target and target.is_in_group("boss"):
		_play_sfx(sfx_hurt_enemy if sfx_hurt_enemy else sfx_hit_medium)
	else:
		var stream := sfx_hit_small
		if amount >= 20 and sfx_hit_heavy:
			stream = sfx_hit_heavy
		elif amount >= 10 and sfx_hit_medium:
			stream = sfx_hit_medium
		_play_sfx(stream)
