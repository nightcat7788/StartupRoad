# 无头编译检查：遍历 res:// 下所有 .gdshader 及 City3DMaquette 全部内联 3D 着色器并强制编译。
# 用法：godot --headless --path godot_v2 --script res://tests/compile_shaders.gd
extends SceneTree

var _done: bool = false


func _process(_delta: float) -> bool:
	if _done:
		return true
	_done = true
	var paths: PackedStringArray = _find("res://", "gdshader")
	var failed: int = 0
	for path in paths:
		print("compiling ", path)
		var shader: Shader = load(path) as Shader
		if shader == null or shader.code.strip_edges().is_empty():
			printerr("SHADER LOAD FAILED: ", path)
			failed += 1
			continue
		shader.get_shader_uniform_list()

	# 校验 City3DMaquette 内联的 7 份 3D 着色器（天空/运河/瀑布/夜景亮窗/楼宇织网/摩天轮/接触暗影）
	var vp: SubViewport = SubViewport.new()
	vp.size = Vector2i(128, 128)
	vp.positional_shadow_atlas_size = 0
	var mq: City3DMaquette = City3DMaquette.new()
	vp.add_child(mq)
	root.add_child(vp)
	var inline_shaders: Dictionary = mq.get_inline_shaders()
	var inline_ok: int = 0
	for s_name in inline_shaders.keys():
		var sh: Shader = inline_shaders[s_name] as Shader
		print("compiling inline:", s_name)
		if sh == null or sh.code.strip_edges().is_empty():
			printerr("INLINE SHADER FAILED: ", s_name)
			failed += 1
			continue
		sh.get_shader_uniform_list()
		inline_ok += 1
	root.remove_child(vp)
	vp.free()

	if failed > 0 or inline_ok < 7:
		printerr("[FAIL] Shader compilation failures=%d inline_ok=%d" % [failed, inline_ok])
		quit(1)
		return true
	print("[PASS] Shaders compiled cleanly: %d .gdshader + %d inline 3D shaders" % [paths.size(), inline_ok])
	print("[SUITE_COMPLETE]")
	quit(0)
	return true


func _find(dir: String, ext: String) -> PackedStringArray:
	var found: PackedStringArray = PackedStringArray()
	for file in DirAccess.get_files_at(dir):
		if file.get_extension() == ext:
			found.append(dir.path_join(file))
	for sub in DirAccess.get_directories_at(dir):
		if not sub.begins_with(".") and sub != "builds":
			found.append_array(_find(dir.path_join(sub), ext))
	return found
