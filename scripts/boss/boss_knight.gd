extends CharacterBody2D

signal health_changed(current: int, max_health: int)
signal phase_changed(phase: int)
signal died
signal attack_telegraph_started(data: AttackData, phase: int)

enum State {
	IDLE,
	RUN,
	ATTACK,
	RECOVERY,
	HURT,
	PHASE_TRANSITION
}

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
@export var attack_data: AttackData
@export var debug_show_state: bool = false
@export var phase_attack_cooldowns := {1: 1.4, 2: 1.0, 3: 0.8}
@export var phase_attack_windups := {1: 0.35, 2: 0.28, 3: 0.2}
@export var phase_one_attacks: Array[AttackData] = []
@export var phase_two_attacks: Array[AttackData] = []
@export var phase_three_attacks: Array[AttackData] = []
@export var phase_one_attack_weights: Array[float] = []
@export var phase_two_attack_weights: Array[float] = []
@export var phase_three_attack_weights: Array[float] = []

var _health: int
var _phase: int = 1
var _facing: int = 1
var _cooldown_timer: float = 0.0
var _target: Node2D
var _base_attack_offset: Vector2
var _attack_offset_distance: float
var _sprite_base_position: Vector2
var _combat_manager: CombatManagerService
var _combat_metadata := {
	"type": "boss"
}
var _state: State = State.IDLE
var _state_timer: float = 0.0
var _attack_data_resolved: AttackData
var _stun_timer: float = 0.0
var _current_attack: AttackData

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _attack_area: Area2D = $AttackArea
@onready var _attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D
@onready var _attack_timer: Timer = $AttackTimer
@onready var _body_shape: CollisionShape2D = $CollisionShape2D
@onready var _phase_manager: PhaseManager = PhaseManager.new()

func _ready() -> void:
	_health = max_health
	_base_attack_offset = _attack_area.position
	_attack_offset_distance = _calculate_attack_offset()
	_attack_area.position = Vector2(_attack_offset_distance * _facing, _base_attack_offset.y)
	_sprite_base_position = _sprite.position
	_apply_sprite_facing_offset()
	_combat_manager = _resolve_combat_manager()
	_init_attack_data()
	_register_combat_shapes()
	_init_phase_manager()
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
			_state = State.RUN
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * delta * 2.0)
		if _cooldown_timer <= 0.0:
			_start_attack()
		elif _sprite.animation != "idle":
			_sprite.play("idle")
			_state = State.IDLE

	_process_state(delta)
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
		_state = State.HURT

func _update_phase() -> void:
	_phase_manager.update_phase(_health, max_health)

func _phase_speed_multiplier() -> float:
	return _phase_manager.speed_multiplier()

func _start_attack() -> void:
	_select_attack_for_phase()
	_cooldown_timer = _attack_cooldown_for_phase() / _phase_speed_multiplier()

	_sprite.play("attack")
	attack_telegraph_started.emit(_current_attack, _phase_manager.get_phase())
	_attack_area.monitoring = true
	_attack_timer.start(_attack_windup_for_phase())
	_state = State.ATTACK

func _on_attack_timer_timeout() -> void:
	_attack_area.monitoring = false
	if _health > 0 and _sprite.animation == "attack":
		_sprite.play("idle")
		_state = State.RECOVERY
		_state_timer = _cooldown_timer

func _on_attack_body_entered(body: Node) -> void:
	if not _attack_area.monitoring or _state != State.ATTACK:
		return
	if body.has_method("take_damage"):
		var damage := _phase_damage()
		if _combat_manager:
			var ctx := {
				"source": "boss_attack",
				"phase": _phase,
				"facing": _facing
			}
			_combat_manager.resolve_hit(_attack_area, body, damage, ctx)
		else:
			body.take_damage(damage, self)

func _phase_damage() -> int:
	var base := _attack_data_resolved.damage if _attack_data_resolved else attack_damage
	return int(base * _phase_manager.damage_multiplier())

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

func _register_combat_shapes() -> void:
	if not _combat_manager:
		return
	_combat_manager.register_hurtbox(self, self, _combat_metadata)
	_combat_manager.register_hitbox(self, _attack_area, _attack_data_resolved, {
		"type": "boss_attack_basic"
	})

func _resolve_combat_manager() -> CombatManagerService:
	return get_tree().get_root().get_node_or_null("CombatManager") as CombatManagerService

func _process_state(delta: float) -> void:
	match _state:
		State.ATTACK:
			# Timer handled by AttackTimer; nothing else to do.
			pass
		State.RECOVERY:
			_state_timer -= delta
			if _state_timer <= 0.0 and _cooldown_timer <= 0.0:
				_state = State.IDLE if is_on_floor() else _state
		State.HURT:
			if _health > 0 and _attack_area.monitoring:
				_attack_area.monitoring = false
			if _stun_timer > 0.0:
				_stun_timer = max(_stun_timer - delta, 0.0)
			if _stun_timer <= 0.0 and is_on_floor():
				_state = State.IDLE

func apply_attack_effects(hit_data: Dictionary) -> void:
	var data: AttackData = hit_data.get("attack_data", null)
	if not data:
		return
	var facing: int = hit_data.get("context", {}).get("facing", 1)
	var kb: Vector2 = data.knockback
	if kb != Vector2.ZERO:
		velocity += Vector2(kb.x * facing, kb.y)
	if data.stun_time > 0.0:
		_stun_timer = max(_stun_timer, data.stun_time)
		_state = State.HURT

func _init_attack_data() -> void:
	if attack_data:
		_attack_data_resolved = attack_data
		return
	var d := AttackData.new()
	d.damage = attack_damage
	_attack_data_resolved = d
	_current_attack = _attack_data_resolved

func _init_phase_manager() -> void:
	if _phase_manager.get_parent() == null:
		add_child(_phase_manager)
	_phase_manager.phase_two_threshold = phase_two_threshold
	_phase_manager.phase_three_threshold = phase_three_threshold
	_phase_manager.phase_changed.connect(_on_phase_changed)
	_phase_manager.update_phase(_health, max_health)

func _attack_cooldown_for_phase() -> float:
	return phase_attack_cooldowns.get(_phase_manager.get_phase(), attack_cooldown)

func _attack_windup_for_phase() -> float:
	return phase_attack_windups.get(_phase_manager.get_phase(), attack_windup)

func _select_attack_for_phase() -> void:
	var phase := _phase_manager.get_phase()
	var pool := _attack_pool_for_phase(phase)
	if pool.is_empty():
		_current_attack = _attack_data_resolved
		return
	var weights := _attack_weights_for_phase(phase)
	_current_attack = _weighted_pick(pool, weights)
	_attack_data_resolved = _current_attack

func _attack_pool_for_phase(phase: int) -> Array:
	match phase:
		2:
			return phase_two_attacks
		3:
			return phase_three_attacks
		_:
			return phase_one_attacks

func _attack_weights_for_phase(phase: int) -> Array:
	match phase:
		2:
			return phase_two_attack_weights
		3:
			return phase_three_attack_weights
		_:
			return phase_one_attack_weights

func _weighted_pick(pool: Array, weights: Array) -> AttackData:
	if weights.size() != pool.size() or weights.is_empty():
		return pool[randi() % pool.size()]
	if _combat_manager:
		return _combat_manager.rand_weighted_pick(pool, weights)
	return pool[0]

func _on_phase_changed(new_phase: int) -> void:
	_phase = new_phase
	phase_changed.emit(_phase)
