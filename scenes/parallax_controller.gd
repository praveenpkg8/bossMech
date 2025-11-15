extends ParallaxBackground

@export var target_path: NodePath
@export var follow_axis := Vector2.ONE

func _ready() -> void:
	if target_path.is_empty():
		var camera := get_viewport().get_camera_2d()
		if camera:
			target_path = camera.get_path()

func _process(delta: float) -> void:
	var target := get_node_or_null(target_path)
	if target:
		scroll_offset = target.global_position * follow_axis
