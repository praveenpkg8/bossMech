extends CharacterBody2D

signal health_changed(current: int, max_health: int)
signal died
signal dealt_damage(amount: int, target: Node)
signal parried(attacker: Node)

enum State {
	IDLE,
	RUN,
	AIR,
	WINDUP,
	ACTIVE,
	RECOVERY,
	HURT,
	PARRY,
	DODGE
}

@export var move_speed: float = 115.0
@export var grounded_acceleration: float = 1200.0
@export var grounded_deceleration: float = 1600.0
@export var air_acceleration: float = 600.0
@export var gravity: float = 1200.0
@export var terminal_velocity: float = 900.0
@export var jump_velocity: float = -340.0
@export var coyote_time: float = 0.08
@export var jump_buffer: float = 0.1
@export var attack_lock_time: float = 0.35
@export var attack_windup_time: float = 0.1
@export var attack_recovery_time: float = 0.1
@export var attack_damage: int = 10
@export var attack_hitbox_duration: float = 0.18
@export var attack_buffer_time: float = 0.15
@export var attack_data: AttackData
@export var combo_attacks: Array[AttackData] = []
@export var combo_reset_time: float = 0.6
@export var parry_window: float = 0.2
@export var parry_cooldown: float = 0.8
@export var parry_stun: float = 0.25
@export var dodge_speed: float = 220.0
@export var dodge_time: float = 0.22
@export var dodge_invincibility: float = 0.2
@export var max_health: int = 100
@export var hurt_invincibility: float = 0.6
@export var debug_show_state: bool = false

const INPUT_MAP := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE, KEY_W, KEY_UP],
	"attack": [KEY_J, KEY_K],
	"parry": [KEY_L],
	"dodge": [KEY_SHIFT, KEY_CTRL]
}

var _attack_timer: float = 0.0
var _facing: int = 1
var _attacking: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _attack_buffer_timer: float = 0.0
var _invincible_timer: float = 0.0
var _health: int
var _base_hitbox_position: Vector2
var _combat_metadata := {
	"type": "player"
}
var _combat_manager: CombatManagerService
var _state: State = State.IDLE
var _state_timer: float = 0.0
var _stun_timer: float = 0.0
var _combo_index: int = 0
var _combo_reset_timer: float = 0.0
var _current_attack_data: AttackData
var _parry_cooldown_timer: float = 0.0
var _dodge_timer: float = 0.0

@onready var _sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var _dust: CPUParticles2D = $DustParticles
@onready var _hitbox: Area2D = $Hitbox
@onready var _hitbox_timer: Timer = $HitboxTimer

func _ready() -> void:
	_ensure_input_actions()
	_sprite.play("idle")
	_sprite.animation_finished.connect(_on_animation_finished)
	_hitbox.body_entered.connect(_on_hitbox_body_entered)
	_hitbox_timer.timeout.connect(_on_hitbox_timer_timeout)
	_base_hitbox_position = _hitbox.position
	_hitbox.position = _base_hitbox_position
	_health = max_health
	health_changed.emit(_health, max_health)
	add_to_group("player")
	_combat_manager = _resolve_combat_manager()
	_init_attack_data()
	_register_combat_shapes()

func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	var movement_locked := _state in [State.WINDUP, State.ACTIVE, State.RECOVERY, State.HURT] or _stun_timer > 0.0
	_handle_horizontal_movement(delta, movement_locked)
	_handle_jump()
	_handle_attack(delta)
	_process_state(delta)
	move_and_slide()
	_update_locomotion_state()
	_update_animation()

func _update_timers(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)

	_jump_buffer_timer = max(_jump_buffer_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer
	if Input.is_action_just_pressed("attack"):
		_attack_buffer_timer = attack_buffer_time
	if Input.is_action_just_pressed("parry"):
		_attempt_parry()
	if Input.is_action_just_pressed("dodge"):
		_attempt_dodge()

	_invincible_timer = max(_invincible_timer - delta, 0.0)
	_attack_buffer_timer = max(_attack_buffer_timer - delta, 0.0)
	_stun_timer = max(_stun_timer - delta, 0.0)
	_combo_reset_timer = max(_combo_reset_timer - delta, 0.0)
	_parry_cooldown_timer = max(_parry_cooldown_timer - delta, 0.0)
	_dodge_timer = max(_dodge_timer - delta, 0.0)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = min(velocity.y + gravity * delta, terminal_velocity)
	elif velocity.y > 0.0:
		velocity.y = 0.0

func _handle_horizontal_movement(delta: float, movement_locked: bool = false) -> void:
	var input_axis := Input.get_axis("move_left", "move_right")
	if _attacking or movement_locked:
		input_axis = 0.0
	if input_axis != 0.0:
		var new_facing: int = sign(input_axis)
		if new_facing != _facing:
			_facing = new_facing
			_sprite.flip_h = _facing < 0
			_hitbox.position = Vector2(abs(_base_hitbox_position.x) * _facing, _base_hitbox_position.y)
		else:
			_sprite.flip_h = _facing < 0
	var accel := grounded_acceleration if is_on_floor() else air_acceleration
	if input_axis != 0.0:
		var target_speed := input_axis * move_speed
		velocity.x = move_toward(velocity.x, target_speed, accel * delta)
	else:
		var decel := grounded_deceleration if is_on_floor() else air_acceleration
		velocity.x = move_toward(velocity.x, 0.0, decel * delta)
	if abs(velocity.x) < 5.0:
		velocity.x = 0.0

func _handle_jump() -> void:
	var can_jump := _coyote_timer > 0.0 or is_on_floor()
	if _jump_buffer_timer > 0.0 and can_jump:
		velocity.y = jump_velocity
		_jump_buffer_timer = 0.0
		_coyote_timer = 0.0

func _handle_attack(delta: float) -> void:
	if Input.is_action_just_pressed("attack") and not _attacking:
		_start_attack()
	elif _attack_buffer_timer > 0.0 and not _attacking:
		_start_attack()

func _start_attack() -> void:
	_attacking = true
	_attack_buffer_timer = 0.0
	_combo_reset_timer = combo_reset_time
	_resolve_current_attack()
	_switch_state(State.WINDUP, attack_windup_time)
	_sprite.play("attack")

func _update_animation() -> void:
	match _state:
		State.WINDUP, State.ACTIVE, State.RECOVERY:
			_sprite.play("attack")
		State.AIR:
			_sprite.play("hurt")
		State.RUN:
			if !_dust.emitting and is_on_floor():
				_emit_dust()
			_sprite.play("run")
		_:
			_sprite.play("idle")

func _emit_dust() -> void:
	_dust.restart()

func _activate_hitbox() -> void:
	if _state != State.ACTIVE:
		return
	_hitbox.monitoring = true
	_hitbox_timer.start(attack_hitbox_duration)

func _on_hitbox_timer_timeout() -> void:
	_hitbox.monitoring = false

func _on_hitbox_body_entered(body: Node) -> void:
	if not _attacking:
		return
	if body.has_method("take_damage"):
		var dmg := _current_attack_data.damage if _current_attack_data else attack_damage
		if _combat_manager:
			var context := {"source": "player_attack", "facing": _facing}
			_combat_manager.resolve_hit(_hitbox, body, dmg, context)
		else:
			body.take_damage(dmg, self)
		dealt_damage.emit(dmg, body)

func take_damage(amount: int, source: Node = null) -> void:
	if _invincible_timer > 0.0 or _state == State.PARRY or _state == State.DODGE:
		return
	_health = clamp(_health - amount, 0, max_health)
	health_changed.emit(_health, max_health)
	_invincible_timer = hurt_invincibility
	if _health <= 0:
		_die()

func _die() -> void:
	died.emit()
	queue_free()

func _on_animation_finished(anim_name: StringName) -> void:
	if anim_name == "attack":
		_attacking = false
		_combo_index = (_combo_index + 1) % max(combo_attacks.size(), 1)
func _ensure_input_actions() -> void:
	for action in INPUT_MAP.keys():
		if not InputMap.has_action(action):
			InputMap.add_action(action)
		for keycode in INPUT_MAP[action]:
			var event := InputEventKey.new()
			event.keycode = keycode
			event.physical_keycode = keycode
			if not InputMap.action_has_event(action, event):
				InputMap.action_add_event(action, event)

func _register_combat_shapes() -> void:
	if not _combat_manager:
		return
	_combat_manager.register_hurtbox(self, self, _combat_metadata)
	_combat_manager.register_hitbox(self, _hitbox, attack_data, {
		"type": "player_attack_basic"
	})

func _resolve_combat_manager() -> CombatManagerService:
	return get_tree().get_root().get_node_or_null("CombatManager") as CombatManagerService

func _init_attack_data() -> void:
	if attack_data:
		return
	var d: AttackData = AttackData.new()
	d.damage = attack_damage
	attack_data = d

func _resolve_current_attack() -> void:
	if combo_attacks.size() > 0:
		var index = min(_combo_index, combo_attacks.size() - 1)
		_current_attack_data = combo_attacks[index]
	else:
		_current_attack_data = attack_data

func _attempt_parry() -> void:
	if _parry_cooldown_timer > 0.0 or _state in [State.WINDUP, State.ACTIVE, State.RECOVERY, State.DODGE]:
		return
	_switch_state(State.PARRY, parry_window)
	_invincible_timer = parry_window
	_parry_cooldown_timer = parry_cooldown

func _attempt_dodge() -> void:
	if _state in [State.WINDUP, State.ACTIVE, State.RECOVERY, State.PARRY]:
		return
	_switch_state(State.DODGE, dodge_time)
	_dodge_timer = dodge_time
	_invincible_timer = max(_invincible_timer, dodge_invincibility)
	velocity.x = dodge_speed * _facing

func apply_attack_effects(hit_data: Dictionary) -> void:
	var data: AttackData = hit_data.get("attack_data", null)
	if not data:
		return
	var facing: int = hit_data.get("context", {}).get("facing", 1)
	var kb: Vector2 = data.knockback
	if kb != Vector2.ZERO:
		velocity += Vector2(kb.x * facing, kb.y)
	if _state == State.PARRY:
		parried.emit(hit_data.get("attacker", null))
	if data.stun_time > 0.0:
		_stun_timer = max(_stun_timer, data.stun_time)
		_switch_state(State.HURT, _stun_timer)

func _process_state(delta: float) -> void:
	match _state:
		State.WINDUP:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_active()
		State.ACTIVE:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_enter_recovery()
		State.RECOVERY:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_attacking = false
				_switch_state(State.IDLE if is_on_floor() else State.AIR)
		State.HURT:
			if _stun_timer <= 0.0 and _invincible_timer <= 0.0 and is_on_floor():
				_switch_state(State.IDLE)
		State.PARRY:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_switch_state(State.IDLE)
		State.DODGE:
			_state_timer -= delta
			if _state_timer <= 0.0:
				_invincible_timer = max(_invincible_timer, 0.0)
				_switch_state(State.IDLE)

func _enter_active() -> void:
	_switch_state(State.ACTIVE, attack_hitbox_duration)
	_activate_hitbox()
	if _current_attack_data and _current_attack_data.parry_window > 0.0:
		_invincible_timer = max(_invincible_timer, _current_attack_data.parry_window)

func _enter_recovery() -> void:
	var remaining: float = max(attack_lock_time - attack_windup_time - attack_hitbox_duration, attack_recovery_time)
	_switch_state(State.RECOVERY, remaining)
	_hitbox.monitoring = false

func _switch_state(new_state: State, duration: float = 0.0) -> void:
	_state = new_state
	_state_timer = duration
	if debug_show_state:
		print_debug("Player state -> %s" % State.keys()[int(new_state)])

func _update_locomotion_state() -> void:
	if _state in [State.WINDUP, State.ACTIVE, State.RECOVERY, State.HURT, State.PARRY, State.DODGE] or _stun_timer > 0.0:
		return
	if not is_on_floor():
		_state = State.AIR
	elif abs(velocity.x) > move_speed * 0.4:
		_state = State.RUN
	else:
		_state = State.IDLE

	if _combo_reset_timer <= 0.0 and _attacking == false:
		_combo_index = 0
