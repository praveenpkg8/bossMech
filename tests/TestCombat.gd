extends Node

var _results := []

func _ready():
	_run_tests()
	for line in _results:
		print(line)
	#get_tree().quit()

func _run_tests() -> void:
	_test_attack_data_knockback()
	_test_combat_manager_resolve()

func _test_attack_data_knockback() -> void:
	var data = AttackData.new()
	data.damage = 5
	data.knockback = Vector2(10, -5)
	var dummy := DummyTarget.new()
	var hit_data := {
		"attack_data": data,
		"context": {"facing": 1},
		"attacker": null
	}
	dummy.apply_attack_effects(hit_data)
	_assert(dummy.knockbacked == Vector2(10, -5), "knockback applied")

func _test_combat_manager_resolve() -> void:
	var mgr := CombatManagerService.new()
	mgr.use_fixed_seed = true
	mgr.rng_seed = 42
	mgr._ready() # manual setup
	var attacker := Node2D.new()
	var target := DummyTarget.new()
	var hitbox := Area2D.new()
	mgr.register_hitbox(attacker, hitbox, null, {})
	mgr.resolve_hit(hitbox, target, 5, {})
	_assert(target.damage_taken == 5, "damage applied via resolve_hit")

func _assert(cond: bool, label: String) -> void:
	_results.append(("PASS" if cond else "FAIL") + ": " + label)

class DummyTarget:
	extends Node2D
	var damage_taken := 0
	var knockbacked := Vector2.ZERO
	func take_damage(amount: int, _src=null):
		damage_taken += amount
	func apply_attack_effects(hit_data: Dictionary):
		var data: AttackData = hit_data.get("attack_data", null)
		if data and data.knockback != Vector2.ZERO:
			knockbacked = data.knockback
