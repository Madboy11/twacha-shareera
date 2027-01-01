class_name ChapterDirector
extends Node

signal chapter_changed(index: int, chapter: ChapterData)
signal station_requested(station_type: String, chapter: ChapterData)
signal explanation_requested(event_id: String, text: String)
signal visited_updated(chapter_id: String, visited_count: int)
signal mute_changed(muted: bool)

@export var event_cooldown_sec: float = 2.0
@export var persist_progress: bool = true
@export var auto_restore_last_chapter: bool = false
@export var progress_path: String = ProgressStore.DEFAULT_PATH

var _chapters: Array[ChapterData] = []
var _current_index: int = 0
var _progress: ProgressStore = null
var _event_last_msec: Dictionary = {}
var _initialized: bool = false


func _ready() -> void:
	initialize(progress_path)
	if auto_restore_last_chapter and _progress != null:
		if not select_chapter(_progress.last_chapter_index, true) and not _chapters.is_empty():
			select_chapter(0, true)
	elif not _chapters.is_empty():
		select_chapter(_current_index, true)


func initialize(custom_progress_path: String = "") -> void:
	if _initialized and (custom_progress_path.is_empty() or custom_progress_path == progress_path):
		return
	if not custom_progress_path.is_empty():
		progress_path = custom_progress_path

	_chapters = SceneCatalog.get_all_chapters()
	_progress = ProgressStore.new(progress_path, maxi(_chapters.size(), 1))
	if persist_progress:
		_progress.load_store()
	_current_index = clampi(_current_index, 0, maxi(_chapters.size() - 1, 0))
	_initialized = true


func get_chapter_count() -> int:
	_ensure_initialized()
	return _chapters.size()


func get_available_chapter_count() -> int:
	_ensure_initialized()
	var count: int = 0
	for chapter in _chapters:
		if SceneCatalog.is_chapter_data_available(chapter):
			count += 1
	return count


func get_max_available_index() -> int:
	_ensure_initialized()
	for i in range(_chapters.size() - 1, -1, -1):
		if SceneCatalog.is_chapter_data_available(_chapters[i]):
			return i
	return -1


func is_chapter_available(index: int) -> bool:
	_ensure_initialized()
	if index < 0 or index >= _chapters.size():
		return false
	return SceneCatalog.is_chapter_data_available(_chapters[index])


func has_next_chapter() -> bool:
	_ensure_initialized()
	for i in range(_current_index + 1, _chapters.size()):
		if SceneCatalog.is_chapter_data_available(_chapters[i]):
			return true
	return false


func has_prev_chapter() -> bool:
	_ensure_initialized()
	for i in range(_current_index - 1, -1, -1):
		if SceneCatalog.is_chapter_data_available(_chapters[i]):
			return true
	return false


func get_current_index() -> int:
	_ensure_initialized()
	return _current_index


func get_chapter(index: int) -> ChapterData:
	_ensure_initialized()
	if index < 0 or index >= _chapters.size():
		return null
	return _chapters[index]


func get_current_chapter() -> ChapterData:
	return get_chapter(_current_index)


func get_progress_store() -> ProgressStore:
	_ensure_initialized()
	return _progress


func is_chapter_visited(index: int) -> bool:
	var chapter: ChapterData = get_chapter(index)
	if chapter == null or _progress == null:
		return false
	return _progress.is_visited(chapter.id)


func is_muted() -> bool:
	_ensure_initialized()
	return _progress.muted if _progress != null else false


func set_muted(muted: bool) -> void:
	_ensure_initialized()
	if _progress == null:
		return
	if _progress.muted == muted:
		return
	_progress.set_muted(muted, persist_progress)
	mute_changed.emit(muted)


func select_chapter(index: int, force_emit: bool = false) -> bool:
	_ensure_initialized()
	if index < 0 or index >= _chapters.size():
		return false
	if not SceneCatalog.is_chapter_data_available(_chapters[index]):
		return false
	if index == _current_index and not force_emit:
		return false

	_current_index = index
	var chapter: ChapterData = _chapters[index]

	if _progress != null:
		var was_visited: bool = _progress.is_visited(chapter.id)
		_progress.mark_visited(chapter.id, false)
		_progress.set_last_chapter_index(index, false)
		if persist_progress:
			_progress.save()
		if not was_visited or force_emit:
			visited_updated.emit(chapter.id, _progress.get_visited_count())

	chapter_changed.emit(index, chapter)
	station_requested.emit(chapter.station_type, chapter)
	return true


func next_chapter() -> bool:
	_ensure_initialized()
	for i in range(_current_index + 1, _chapters.size()):
		if SceneCatalog.is_chapter_data_available(_chapters[i]):
			return select_chapter(i)
	return false


func prev_chapter() -> bool:
	_ensure_initialized()
	for i in range(_current_index - 1, -1, -1):
		if SceneCatalog.is_chapter_data_available(_chapters[i]):
			return select_chapter(i)
	return false


func go_hub() -> bool:
	return select_chapter(0)


func restore_last_chapter() -> bool:
	_ensure_initialized()
	if _progress == null:
		return false
	if not is_chapter_available(_progress.last_chapter_index):
		return select_chapter(0, true)
	return select_chapter(_progress.last_chapter_index, true)


func request_explanation(event_id: String, override_text: String = "", ignore_cooldown: bool = false) -> bool:
	_ensure_initialized()
	var clean_id: String = event_id.strip_edges()
	if clean_id.is_empty():
		return false

	var now_msec: int = Time.get_ticks_msec()
	var cooldown_msec: int = int(maxf(event_cooldown_sec, 0.0) * 1000.0)
	if not ignore_cooldown and _event_last_msec.has(clean_id):
		var elapsed_msec: int = now_msec - int(_event_last_msec[clean_id])
		if elapsed_msec < cooldown_msec:
			return false

	var chapter: ChapterData = get_current_chapter()
	var text: String = override_text.strip_edges()
	if text.is_empty() and chapter != null:
		text = chapter.get_cue_text(clean_id).strip_edges()
	if text.is_empty():
		return false

	_event_last_msec[clean_id] = now_msec
	explanation_requested.emit(clean_id, text)
	return true


func reset_event_cooldowns() -> void:
	_event_last_msec.clear()


static func connect_listener_once(sig: Signal, listener: Callable) -> bool:
	if sig.is_connected(listener):
		return false
	var err: Error = sig.connect(listener)
	return err == OK


func _ensure_initialized() -> void:
	if not _initialized:
		initialize(progress_path)
