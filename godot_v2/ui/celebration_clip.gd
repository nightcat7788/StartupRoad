extends TextureRect

# 影片均取自项目原视频。每段 70 帧，按演出的实际时长播放。
# 后台只预读一帧，主线程重复使用同一张 GPU 纹理。切换或跳过时释放解码器。
const FRAME_COUNT := 70

class FrameSource extends RefCounted:
	var archive := ZIPReader.new()
	var image: Image
	var valid := false

	func decode(index: int) -> void:
		image = Image.new()
		var buffer := archive.read_file("%02d.jpg" % index)
		valid = not buffer.is_empty() and image.load_jpg_from_buffer(buffer) == OK


var _source := FrameSource.new()
var _duration: float
var _elapsed := 0.0
var _task := -1
var _pending := 0
var _frame: ImageTexture


func open(path: String, duration: float) -> bool:
	if duration <= 0.0 or not FileAccess.file_exists(path) or _source.archive.open(path) != OK:
		return false
	if _source.archive.get_files().size() != FRAME_COUNT:
		_source.archive.close()
		return false
	_source.decode(0)
	if not _source.valid:
		_source.archive.close()
		return false
	_duration = duration
	_frame = ImageTexture.create_from_image(_source.image)
	texture = _frame
	expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	modulate.a = 0.0
	return true


func _ready() -> void:
	if _duration <= 0.0 or _source == null:
		set_process(false)
		return
	_queue_frame(1)


func _queue_frame(index: int) -> void:
	_pending = index
	_task = WorkerThreadPool.add_task(_source.decode.bind(index))


func _process(delta: float) -> void:
	if _duration <= 0.0 or _task < 0:
		set_process(false)
		return
	_elapsed += delta
	var desired := mini(FRAME_COUNT - 1, int(_elapsed * FRAME_COUNT / _duration))
	if desired < _pending or not WorkerThreadPool.is_task_completed(_task):
		return
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	if not _source.valid or _source.image.get_size() != Vector2i(_frame.get_size()):
		set_process(false)
		return
	_frame.update(_source.image)
	if _pending == FRAME_COUNT - 1:
		set_process(false)
	else:
		_queue_frame(mini(desired + 1, FRAME_COUNT - 1))


func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
	_source.archive.close()
