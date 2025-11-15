extends CharacterBody2D

signal health_changed(current: int, max_health: int)
signal died
signal dealt_damage(amount: int, target: Node)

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
@export var attack_damage: int = 10
@export var attack_hitbox_duration: float = 0.18
@export var max_health: int = 100
@export var hurt_invincibility: float = 0.6

const INPUT_MAP := {
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
	"jump": [KEY_SPACE, KEY_W, KEY_UP],
	"attack": [KEY_J, KEY_K]
}

var _attack_timer: float = 0.0
var _facing: int = 1
var _attacking: bool = false
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _invincible_timer: float = 0.0
var _health: int
var _base_hitbox_position: Vector2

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

func _physics_process(delta: float) -> void:
	_update_timers(delta)
	_apply_gravity(delta)
	_handle_horizontal_movement(delta)
	_handle_jump()
	_handle_attack(delta)
	move_and_slide()
	_update_animation()

func _update_timers(delta: float) -> void:
	if is_on_floor():
		_coyote_timer = coyote_time
	else:
		_coyote_timer = max(_coyote_timer - delta, 0.0)

	_jump_buffer_timer = max(_jump_buffer_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer

	_invincible_timer = max(_invincible_timer - delta, 0.0)

func _apply_gravity(delta: float) -> void:
	if not is_on_floor():
		velocity.y = min(velocity.y + gravity * delta, terminal_velocity)
	elif velocity.y > 0.0:
		velocity.y = 0.0

func _handle_horizontal_movement(delta: float) -> void:
	var input_axis := Input.get_axis("move_left", "move_right")
	if _attacking:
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
	if _attacking:
		_attack_timer -= delta
		if _attack_timer <= 0.0:
			_attacking = false

func _start_attack() -> void:
	_attacking = true
	_attack_timer = attack_lock_time
	_sprite.play("attack")
	_activate_hitbox()

func _update_animation() -> void:
	if _attacking:
		return
	if not is_on_floor():
		_sprite.play("hurt")
	elif abs(velocity.x) > move_speed * 0.4:
		if !_dust.emitting and is_on_floor():
			_emit_dust()
		_sprite.play("run")
	else:
		_sprite.play("idle")

func _emit_dust() -> void:
	_dust.restart()

func _activate_hitbox() -> void:
	_hitbox.monitoring = true
	_hitbox_timer.start(attack_hitbox_duration)

func _on_hitbox_timer_timeout() -> void:
	_hitbox.monitoring = false

func _on_hitbox_body_entered(body: Node) -> void:
	if not _attacking:
		return
	if body.has_method("take_damage"):
		body.take_damage(attack_damage, self)
		dealt_damage.emit(attack_damage, body)

func take_damage(amount: int, source: Node = null) -> void:
	if _invincible_timer > 0.0:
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
