class_name SceneCatalog
extends RefCounted

const CHAPTER_PATHS: PackedStringArray = [
	"res://data/chapters/01_welcome.tres",
	"res://data/chapters/02_intro_twacha.tres",
	"res://data/chapters/03_seven_layers.tres",
	"res://data/chapters/04_vrihi_pramana.tres",
	"res://data/chapters/05_avabhasini.tres",
	"res://data/chapters/06_lohita.tres",
	"res://data/chapters/07_shweta.tres",
	"res://data/chapters/08_tamra.tres",
	"res://data/chapters/09_vedini.tres",
	"res://data/chapters/10_rohini.tres",
	"res://data/chapters/11_mamsadhara.tres",
	"res://data/chapters/12_summary.tres",
]

static var SCENES: Array[Dictionary] = []
static var _chapters: Array[ChapterData] = []
static var _loaded: bool = false


static func _static_init() -> void:
	_ensure_loaded()


static func _ensure_loaded() -> void:
	if _loaded and _chapters.size() == CHAPTER_PATHS.size():
		return
	reload()


static func reload() -> void:
	_chapters.clear()
	SCENES.clear()
	for path in CHAPTER_PATHS:
		if not ResourceLoader.exists(path):
			push_warning("SceneCatalog: missing chapter resource at %s" % path)
			continue
		var chapter := ResourceLoader.load(path) as ChapterData
		if chapter == null:
			push_warning("SceneCatalog: failed to load ChapterData at %s" % path)
			continue
		_chapters.append(chapter)
		SCENES.append(chapter.to_catalog_entry())
	_loaded = _chapters.size() == CHAPTER_PATHS.size()


static func get_count() -> int:
	_ensure_loaded()
	return _chapters.size()


static func get_chapter(index: int) -> ChapterData:
	_ensure_loaded()
	if index < 0 or index >= _chapters.size():
		return null
	return _chapters[index]


static func get_all_chapters() -> Array[ChapterData]:
	_ensure_loaded()
	return _chapters.duplicate()


static func get_scene(index: int) -> Dictionary:
	_ensure_loaded()
	if index < 0 or index >= SCENES.size():
		return {}
	return SCENES[index]


static func is_available(entry: Dictionary) -> bool:
	if entry.is_empty():
		return false
	if bool(entry.get("available", false)):
		return true
	var path: String = str(entry.get("scene_path", ""))
	return not path.is_empty() and ResourceLoader.exists(path)
