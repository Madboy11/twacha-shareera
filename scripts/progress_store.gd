class_name ProgressStore
extends RefCounted

const DEFAULT_PATH: String = "user://progress.cfg"
const SAVE_VERSION: int = 1
const SECTION_META: String = "meta"
const SECTION_PROGRESS: String = "progress"

var file_path: String = DEFAULT_PATH
var max_chapter_index: int = 11

var version: int = SAVE_VERSION
var visited_chapters: PackedStringArray = PackedStringArray()
var last_chapter_index: int = 0
var muted: bool = false


func _init(custom_path: String = DEFAULT_PATH, chapter_count: int = 12) -> void:
	file_path = custom_path if not custom_path.is_empty() else DEFAULT_PATH
	max_chapter_index = maxi(chapter_count - 1, 0)


func reset(remove_files: bool = false) -> void:
	version = SAVE_VERSION
	visited_chapters = PackedStringArray()
	last_chapter_index = 0
	muted = false
	if remove_files:
		_remove_if_exists(file_path)
		_remove_if_exists(file_path + ".bak")
		_remove_if_exists(file_path + ".tmp")


func mark_visited(chapter_id: String, auto_save: bool = false) -> void:
	var clean_id: String = chapter_id.strip_edges()
	if clean_id.is_empty():
		return
	if not visited_chapters.has(clean_id):
		visited_chapters.append(clean_id)
	if auto_save:
		save()


func is_visited(chapter_id: String) -> bool:
	return visited_chapters.has(chapter_id.strip_edges())


func get_visited_count() -> int:
	return visited_chapters.size()


func set_last_chapter_index(index: int, auto_save: bool = false) -> void:
	last_chapter_index = clampi(index, 0, max_chapter_index)
	if auto_save:
		save()


func set_muted(is_muted: bool, auto_save: bool = false) -> void:
	muted = is_muted
	if auto_save:
		save()


func save() -> Error:
	var cfg := ConfigFile.new()
	cfg.set_value(SECTION_META, "version", SAVE_VERSION)

	var visited_list: Array[String] = []
	for chapter_id in visited_chapters:
		visited_list.append(chapter_id)
	cfg.set_value(SECTION_PROGRESS, "visited_chapters", visited_list)
	cfg.set_value(SECTION_PROGRESS, "last_chapter_index", clampi(last_chapter_index, 0, max_chapter_index))
	cfg.set_value(SECTION_PROGRESS, "muted", muted)

	var abs_target: String = ProjectSettings.globalize_path(file_path)
	var abs_dir: String = abs_target.get_base_dir()
	if not abs_dir.is_empty():
		var dir_err: Error = DirAccess.make_dir_recursive_absolute(abs_dir)
		if dir_err != OK and dir_err != ERR_ALREADY_EXISTS:
			push_warning("ProgressStore: failed to create directory %s (err=%d)" % [abs_dir, dir_err])
			return dir_err

	var tmp_path: String = file_path + ".tmp"
	var bak_path: String = file_path + ".bak"
	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var abs_bak: String = ProjectSettings.globalize_path(bak_path)

	var write_err: Error = cfg.save(tmp_path)
	if write_err != OK:
		push_warning("ProgressStore: failed to write temp file %s (err=%d)" % [tmp_path, write_err])
		return write_err

	if FileAccess.file_exists(file_path):
		if FileAccess.file_exists(bak_path):
			DirAccess.remove_absolute(abs_bak)
		var bak_err: Error = DirAccess.rename_absolute(abs_target, abs_bak)
		if bak_err != OK:
			push_warning("ProgressStore: failed to rotate backup %s (err=%d)" % [bak_path, bak_err])
			return bak_err

	var swap_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if swap_err != OK:
		push_warning("ProgressStore: failed to finalize atomic rename %s (err=%d)" % [file_path, swap_err])
		return swap_err

	return OK


func load_store() -> bool:
	var candidates: PackedStringArray = [file_path, file_path + ".bak"]
	for candidate in candidates:
		if not FileAccess.file_exists(candidate):
			continue
		var raw_text: String = FileAccess.get_file_as_string(candidate)
		if raw_text.strip_edges().is_empty():
			continue
		var cfg := ConfigFile.new()
		var err: Error = cfg.load(candidate)
		if err != OK:
			continue
		if _apply_config(cfg):
			return true

	reset(false)
	return false


func _apply_config(cfg: ConfigFile) -> bool:
	if not cfg.has_section(SECTION_META) or not cfg.has_section(SECTION_PROGRESS):
		return false

	var raw_version: Variant = cfg.get_value(SECTION_META, "version", null)
	if not (raw_version is int):
		return false
	var loaded_version: int = int(raw_version)
	if loaded_version < 1 or loaded_version > SAVE_VERSION:
		return false

	var raw_last: Variant = cfg.get_value(SECTION_PROGRESS, "last_chapter_index", 0)
	if not (raw_last is int):
		return false

	var raw_muted: Variant = cfg.get_value(SECTION_PROGRESS, "muted", false)
	if not (raw_muted is bool):
		return false

	var raw_visited: Variant = cfg.get_value(SECTION_PROGRESS, "visited_chapters", [])
	if not (raw_visited is Array):
		return false

	var clean_visited := PackedStringArray()
	for entry in raw_visited:
		if not (entry is String):
			return false
		var chapter_id: String = str(entry).strip_edges()
		if not chapter_id.is_empty() and not clean_visited.has(chapter_id):
			clean_visited.append(chapter_id)

	version = loaded_version
	visited_chapters = clean_visited
	last_chapter_index = clampi(int(raw_last), 0, max_chapter_index)
	muted = bool(raw_muted)
	return true


func _remove_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
