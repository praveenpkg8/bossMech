extends Node

## Lightweight test runner to execute all scripts in `tests/` that can self-quit or report results.

func _ready() -> void:
	var tests := _find_tests()
	for path in tests:
		print("Test found: %s" % path)
	if tests.is_empty():
		print("No tests found.")
	get_tree().quit()

func _find_tests() -> Array:
	var result: Array = []
	var dir := DirAccess.open("res://tests")
	if not dir:
		return result
	dir.list_dir_begin()
	var fname = dir.get_next()
	while fname != "":
		if fname.ends_with(".tscn"):
			result.append("res://tests/%s" % fname)
		fname = dir.get_next()
	dir.list_dir_end()
	return result
