extends SceneTree

const TARGET_DIR := "res://assets/boss_assets"

func _initialize() -> void:
    var pngs: Array[String] = []
    _collect_pngs(TARGET_DIR, pngs)
    for path in pngs:
        var res = ResourceLoader.load(path)
        if res:
            print("Imported: %s" % path)
        else:
            push_error("Failed to import %s" % path)
    quit()

func _collect_pngs(dir_path: String, out: Array[String]) -> void:
    if !DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir_path)):
        push_error("Missing dir: %s" % dir_path)
        return
    var dir := DirAccess.open(dir_path)
    dir.list_dir_begin()
    while true:
        var name := dir.get_next()
        if name == "":
            break
        if name.begins_with("."):
            continue
        var full_path := "%s/%s" % [dir_path, name]
        if dir.current_is_dir():
            _collect_pngs(full_path, out)
        elif name.to_lower().ends_with(".png"):
            out.append(full_path)
    dir.list_dir_end()
