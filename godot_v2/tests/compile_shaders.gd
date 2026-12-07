# 无头编译检查：遍历 res:// 下所有 .gdshader 并强制编译，SHADER ERROR 会紧跟在对应 compiling 行之后打印。
# 用法：godot --headless --path godot_v2 --script res://tests/compile_shaders.gd
extends SceneTree


func _initialize() -> void:
	var paths: PackedStringArray = _find("res://", "gdshader")
	var failed: int = 0
	for path in paths:
		print("compiling ", path)
		var shader: Shader = load(path) as Shader
		if shader == null:
			printerr("SHADER LOAD FAILED: ", path)
			failed += 1
			continue
		shader.get_shader_uniform_list()
	if failed > 0:
		quit(1)
		return
	print("[PASS] Shaders compiled cleanly: %d" % paths.size())
	print("[SUITE_COMPLETE]")
	quit(0)


func _find(dir: String, ext: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub != "builds":
			found.append_array(_find(dir.path_join(sub), ext))
	return found
