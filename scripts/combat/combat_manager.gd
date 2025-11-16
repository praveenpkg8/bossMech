class_name CombatManagerService
extends Node

signal hitbox_registered(owner: Node, hitbox: Area2D)
signal hurtbox_registered(owner: Node, hurtbox: CollisionObject2D)
signal hitbox_unregistered(hitbox: Area2D)
signal hurtbox_unregistered(hurtbox: CollisionObject2D)
signal hit_resolved(hit_data: Dictionary)
signal damage_applied(attacker: Node, target: Node, amount: int)

@export var use_fixed_seed: bool = true
@export var rng_seed: int = 1337

const _KEY_OWNER := "owner"
const _KEY_METADATA := "metadata"
const _KEY_ATTACK_DATA := "attack_data"

var _hitboxes: Dictionary = {}
var _hurtboxes: Dictionary = {}
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	if use_fixed_seed:
		_rng.seed = rng_seed
	else:
		_rng.randomize()

func register_hitbox(owner: Node, hitbox: Area2D, attack_data: Variant = null, metadata: Dictionary = {}) -> void:
	if not is_instance_valid(owner) or not is_instance_valid(hitbox):
		return
	_hitboxes[hitbox] = {
		_KEY_OWNER: owner,
		_KEY_METADATA: metadata,
		_KEY_ATTACK_DATA: attack_data
	}
	hitbox.tree_exited.connect(_on_hitbox_tree_exit.bind(hitbox), CONNECT_ONE_SHOT)
	hitbox_registered.emit(owner, hitbox)

func unregister_hitbox(hitbox: Area2D) -> void:
	if hitbox in _hitboxes:
		_hitboxes.erase(hitbox)
		hitbox_unregistered.emit(hitbox)

func register_hurtbox(owner: Node, hurtbox: CollisionObject2D, metadata: Dictionary = {}) -> void:
	if not is_instance_valid(owner) or not is_instance_valid(hurtbox):
		return
	_hurtboxes[hurtbox] = {
		_KEY_OWNER: owner,
		_KEY_METADATA: metadata
	}
	hurtbox.tree_exited.connect(_on_hurtbox_tree_exit.bind(hurtbox), CONNECT_ONE_SHOT)
	hurtbox_registered.emit(owner, hurtbox)

func unregister_hurtbox(hurtbox: CollisionObject2D) -> void:
	if hurtbox in _hurtboxes:
		_hurtboxes.erase(hurtbox)
		hurtbox_unregistered.emit(hurtbox)

func resolve_hit(hitbox: Area2D, target: Node, amount: int, context: Dictionary = {}) -> void:
	if amount <= 0 or not is_instance_valid(hitbox) or not is_instance_valid(target):
		return
	var hitbox_entry: Dictionary = _hitboxes.get(hitbox, {})
	var attacker: Node = hitbox_entry.get(_KEY_OWNER)
	var hit_data := {
		"attacker": attacker,
		"target": target,
		"hitbox": hitbox,
		"amount": amount,
		"attack_data": hitbox_entry.get(_KEY_ATTACK_DATA),
		"metadata": hitbox_entry.get(_KEY_METADATA, {}),
		"context": context
	}
	hit_resolved.emit(hit_data)
	var attack_data: AttackData = hitbox_entry.get(_KEY_ATTACK_DATA)
	hit_data.attack_data = attack_data
	if attack_data and target.has_method("apply_attack_effects"):
		target.apply_attack_effects(hit_data)
	if target.has_method("take_damage"):
		target.take_damage(amount, attacker)
		damage_applied.emit(attacker, target, amount)

func get_hitbox_metadata(hitbox: Area2D) -> Dictionary:
	return _hitboxes.get(hitbox, {}).get(_KEY_METADATA, {})

func get_hurtbox_metadata(hurtbox: CollisionObject2D) -> Dictionary:
	return _hurtboxes.get(hurtbox, {}).get(_KEY_METADATA, {})

func _on_hitbox_tree_exit(hitbox: Area2D) -> void:
	unregister_hitbox(hitbox)

func _on_hurtbox_tree_exit(hurtbox: CollisionObject2D) -> void:
	unregister_hurtbox(hurtbox)

func rand_weighted_pick(pool: Array, weights: Array) -> Variant:
	if weights.size() != pool.size() or pool.is_empty():
		return pool[randi() % pool.size()]
	var total := 0.0
	for w in weights:
		total += float(w)
	if total <= 0.0:
		return pool[0]
	var roll := _rng.randf() * total
	var accum := 0.0
	for i in range(pool.size()):
		accum += float(weights[i])
		if roll <= accum:
			return pool[i]
	return pool[pool.size() - 1]
