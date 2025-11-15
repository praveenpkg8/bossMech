extends CharacterBody2D

signal health_changed(current: int, max_health: int)
signal phase_changed(phase: int)
signal died

@export var max_health: int = 250
@export var move_speed: float = 80.0
@export var attack_damage: int = 15
@export var attack_range: float = 36.0
@export var attack_cooldown: float = 1.4
@export var attack_windup: float = 0.35
@export var phase_two_threshold: float = 0.66
@export var phase_three_threshold: float = 0.33
@export var target_path: NodePath
@export var gravity: float = 1200.0
@export var terminal_velocity: float = 900.0
@export var attack_offset_extra: float = 0.0
@export var sprite_left_offset: float = 0.5
@export var sprite_right_offset: float = 2.0

var _health: int
var _phase: int = 1
var _facing: int = 1
var _cooldown_timer: float = 0.0
var _target: Node2D
var _base_attack_offset: Vector2
var _attack_offset_distance: float
var _sprite_base_position: Vector2
@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _attack_area: Area2D = $AttackArea
@onready var _attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var _attack_timer: Timer = $AttackTimer
@onready var _body_shape: CollisionShape2D = $CollisionShape2D

func _ready() -> void:
	_health = max_health
	_base_attack_offset = _attack_area.position
	_attack_offset_distance = _calculate_attack_offset()
	_attack_area.position = Vector2(_attack_offset_distance * _facing, _base_attack_offset.y)
	_sprite_base_position = _sprite.position
	_apply_sprite_facing_offset()
	_attack_area.body_entered.connect(_on_attack_body_entered)
	_attack_timer.timeout.connect(_on_attack_timer_timeout)
	_attack_area.monitoring = false
	_sprite.play("idle")
	_resolve_target()
	add_to_group("boss")
	health_changed.emit(_health, max_health)
	phase_changed.emit(_phase)

func _physics_process(delta: float) -> void:
	_apply_gravity(delta, true)

	if not _target or not is_instance_valid(_target):
		_resolve_target()
		move_and_slide()
		return

	var to_target: Vector2 = _target.global_position - global_position
	_update_facing(sign(to_target.x) if to_target.x != 0 else _facing)

	_cooldown_timer = max(_cooldown_timer - delta, 0.0)

	var distance: float = abs(to_target.x)
	if _attack_area.monitoring:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 4.0)
	elif distance > attack_range:
		var desired_speed: float = move_speed * _phase_speed_multiplier()
		velocity.x = move_toward(velocity.x, desired_speed * _facing, desired_speed * delta)
		if not _sprite.is_playing() or _sprite.animation != "run":
			_sprite.play("run")
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 2.0)
		if _cooldown_timer <= 0.0:
			_start_attack()
		elif _sprite.animation != "idle":
			_sprite.play("idle")

	move_and_slide()

func take_damage(amount: int, _source: Node = null) -> void:
	if _health <= 0:
		return
	_health = clamp(_health - amount, 0, max_health)
	health_changed.emit(_health, max_health)
	_update_phase()
	if _health <= 0:
		_die()
	elif _sprite.animation != "hurt" and not _attack_area.monitoring:
		_sprite.play("hurt")

func _update_phase() -> void:
	var ratio: float = float(_health) / float(max_health)
	var new_phase: int = 1
	if ratio <= phase_three_threshold:
		new_phase = 3
	elif ratio <= phase_two_threshold:
		new_phase = 2
	if new_phase != _phase:
		_phase = new_phase
		phase_changed.emit(_phase)

func _phase_speed_multiplier() -> float:
	match _phase:
		2:
			return 1.2
		3:
			return 1.4
		_:
			return 1.0

func _start_attack() -> void:
	_cooldown_timer = attack_cooldown / _phase_speed_multiplier()

	_sprite.play("attack")
	_attack_area.monitoring = true
	_attack_timer.start(attack_windup)

func _on_attack_timer_timeout() -> void:
	_attack_area.monitoring = false
	if _health > 0 and _sprite.animation == "attack":
		_sprite.play("idle")

func _on_attack_body_entered(body: Node) -> void:
	if not _attack_area.monitoring:
		return
	if body.has_method("take_damage"):
		body.take_damage(_phase_damage(), self)

func _phase_damage() -> int:
	match _phase:
		2:
			return int(attack_damage * 1.2)
		3:
			return int(attack_damage * 1.5)
		_:
			return attack_damage

func _update_facing(direction: int) -> void:
	if direction == 0:
		return
	_facing = direction
	_sprite.flip_h = _facing < 0
	_attack_area.position = Vector2(_attack_offset_distance * _facing, _base_attack_offset.y)
	_apply_sprite_facing_offset()

func _resolve_target() -> void:
	if target_path != NodePath():
		_target = get_node_or_null(target_path)
	if not _target:
		var players = get_tree().get_nodes_in_group("player")
		if players:
			_target = players[0] as Node2D

func _die() -> void:
	died.emit()
	queue_free()

func _apply_gravity(delta: float, reset_on_floor: bool) -> void:
	if not is_on_floor():
		velocity.y = min(velocity.y + gravity * delta, terminal_velocity)
	elif reset_on_floor and velocity.y > 0.0:
		velocity.y = 0.0

func _calculate_attack_offset() -> float:
	var distance: float = abs(_base_attack_offset.x)
	var body_half: float = _shape_half_width(_body_shape.shape)
	var attack_half: float = _shape_half_width(_attack_shape.shape)
	if body_half > 0.0 and attack_half > 0.0:
		distance = body_half + attack_half + max(attack_offset_extra, 0.0)
	return distance

func _shape_half_width(shape: Shape2D) -> float:
	if shape is RectangleShape2D:
		return (shape as RectangleShape2D).size.x * 0.5
	if shape is CapsuleShape2D:
		return (shape as CapsuleShape2D).radius
	if shape is CircleShape2D:
		return (shape as CircleShape2D).radius
	return 0.0

func _apply_sprite_facing_offset() -> void:
	var offset := sprite_right_offset if _facing > 0 else -sprite_left_offset
	_sprite.position = _sprite_base_position + Vector2(offset, 0.0)
