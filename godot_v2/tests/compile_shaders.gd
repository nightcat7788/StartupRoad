# 无头编译检查：遍历 res:// 下所有 .gdshader 并强制编译，SHADER ERROR 会紧跟在对应 compiling 行之后打印。
# 用法：godot --headless --path godot_v2 --script res://tests/compile_shaders.gd
extends SceneTree


func _initialize() -> void:
	var paths: PackedStringArray = _find("res://", "gdshader")
	for path in paths:
		print("compiling ", path)
		var shader: Shader = load(path) as Shader
		if shader == null:
			print("SHADER LOAD FAILED: ", path)
			continue
		shader.get_shader_uniform_list()
	print("COMPILED_SHADERS=%d" % paths.size())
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
