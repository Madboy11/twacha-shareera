extends SceneTree

const TEST_SAVE_PATH := "user://test_task4_progress.cfg"
const EXPECTED_STATIONS := [
	"body_hub",
	"intro_milk",
	"scroll_layers",
	"vrihi_intro",
	"layer_focus",
	"layer_focus",
	"layer_focus",
	"layer_focus",
	"layer_focus",
	"layer_focus",
	"layer_focus",
	"summary",
]
const REQUIRED_CUES := [
	"enter_far",
	"enter_near",
	"leave_near",
	"explode_open",
	"explode_close",
	"layer_isolated",
	"rotate_inspect",
	"vrihi_sliced",
]

var _failed: int = 0
var _chapter_events: Array = []
var _station_events: Array = []
var _explanation_events: Array = []


func _check(cond: bool, msg: String) -> void:
	if not cond:
		_failed += 1
		push_error("FAIL: " + msg)


func _on_chapter_changed(index: int, chapter: ChapterData) -> void:
	_chapter_events.append([index, chapter.id])


func _on_station_requested(station_type: String, chapter: ChapterData) -> void:
	_station_events.append([station_type, chapter.number])


func _on_explanation_requested(event_id: String, text: String) -> void:
	_explanation_events.append([event_id, text])


func _initialize() -> void:
	_test_scene_catalog_and_chapters()
	_test_verbatim_preservation()
	_test_progress_store()
	_test_chapter_director()
	print("TASK-4 headless test results: %d failed" % _failed)
	quit(1 if _failed > 0 else 0)


func _test_scene_catalog_and_chapters() -> void:
	SceneCatalog.reload()
	_check(SceneCatalog.get_count() == 12, "Expected 12 chapters, got %d" % SceneCatalog.get_count())
	_check(SceneCatalog.SCENES.size() == 12, "Expected SceneCatalog.SCENES size 12")

	var total_disease_photos: int = 0
	for i in 12:
		var ch: ChapterData = SceneCatalog.get_chapter(i)
		_check(ch != null, "Chapter %d is null" % (i + 1))
		if ch == null:
			continue

		_check(ch.number == i + 1, "Chapter %d number mismatch: %d" % [i + 1, ch.number])
		_check(ch.station_type == EXPECTED_STATIONS[i], "Chapter %d station_type %s != %s" % [i + 1, ch.station_type, EXPECTED_STATIONS[i]])

		var expected_focus: int = (i - 4) if (i >= 4 and i <= 10) else -1
		_check(ch.focus_layer_index == expected_focus, "Chapter %d focus_layer_index %d != %d" % [i + 1, ch.focus_layer_index, expected_focus])

		var entry: Dictionary = SceneCatalog.get_scene(i)
		_check(SceneCatalog.is_available(entry), "Chapter %d is_available() must be true" % (i + 1))
		_check(entry.get("scene_path", "") == "res://scenes/main.tscn", "Chapter %d scene_path must keep persistent main.tscn" % (i + 1))
		_check(not str(entry.get("title", "")).is_empty(), "Chapter %d dict title empty" % (i + 1))
		_check(ch.disease_labels.size() == ch.disease_texture_paths.size(), "Chapter %d disease array mismatch" % (i + 1))

		for path in ch.disease_texture_paths:
			_check(ResourceLoader.exists(path), "Missing disease texture: %s" % path)
			total_disease_photos += 1

		for cue_key in REQUIRED_CUES:
			_check(not ch.get_cue_text(cue_key).is_empty(), "Chapter %d missing cue %s" % [i + 1, cue_key])

		if ch.has_shloka():
			_check(ch.shloka_audio_path == "res://assests/audio/shlokas/ch%02d_shloka.ogg" % (i + 1), "Chapter %d shloka audio path mismatch: %s" % [i + 1, ch.shloka_audio_path])
		else:
			_check(ch.shloka_audio_path.is_empty(), "Chapter %d has no shloka so shloka_audio_path should be empty" % (i + 1))
		_check(ch.narration_audio_path == "res://assests/audio/narration/ch%02d_narration.ogg" % (i + 1), "Chapter %d narration audio path mismatch" % (i + 1))

	_check(total_disease_photos == 30, "Expected 30 total disease photos across layers 1-7, got %d" % total_disease_photos)


func _test_verbatim_preservation() -> void:
	var raw_text: String = FileAccess.get_file_as_string("res://data/chapters_source_verbatim.json")
	var parsed: Variant = JSON.parse_string(raw_text)
	_check(parsed is Dictionary, "chapters_source_verbatim.json must parse as Dictionary")
	if not (parsed is Dictionary):
		return
	var scenes: Array = parsed.get("scenes", [])
	_check(scenes.size() == 12, "Expected 12 verbatim JSON scenes")

	for i in scenes.size():
		var src: Dictionary = scenes[i]
		var ch: ChapterData = SceneCatalog.get_chapter(i)
		if ch == null:
			continue
		_check(ch.title == str(src.get("title", "")), "Verbatim title drift on scene %d" % (i + 1))
		_check(ch.shloka_text == str(src.get("shloka", "")), "Verbatim shloka drift on scene %d" % (i + 1))
		_check(ch.citation == str(src.get("citation", "")), "Verbatim citation drift on scene %d" % (i + 1))
		_check(ch.narration_text == str(src.get("narration", "")), "Verbatim narration drift on scene %d" % (i + 1))
		_check(ch.animation_note == str(src.get("animation_note", "")), "Verbatim animation_note drift on scene %d" % (i + 1))

	var ch7: ChapterData = SceneCatalog.get_chapter(6)
	_check("one-twelveth" in ch7.narration_text, "Scene 7 must preserve verbatim 'one-twelveth'")
	_check("Mashak" in ch7.disease_labels, "Scene 7 must preserve verbatim 'Mashak'")

	var ch8: ChapterData = SceneCatalog.get_chapter(7)
	_check("चतुर्थी ताम्रा नामS" in ch8.shloka_text, "Scene 8 must preserve verbatim 'चतुर्थी ताम्रा नामS'")

	var ch10: ChapterData = SceneCatalog.get_chapter(9)
	_check("5 equal parts" in ch10.animation_note, "Scene 10 must preserve verbatim PDF animation_note")
	_check(ch10.vrihi_numerator == 1 and ch10.vrihi_denominator == 1 and ch10.vrihi_grain_count == 1, "Scene 10 Vrihi should be 1/1")

	var ch11: ChapterData = SceneCatalog.get_chapter(10)
	_check("Vidhradi" in ch11.disease_labels, "Scene 11 must preserve verbatim 'Vidhradi'")
	_check(ch11.vrihi_numerator == 2 and ch11.vrihi_grain_count == 2, "Scene 11 Vrihi should be 2 grains")

	# Verify duplicate(true) leaves shared .tres untouched.
	var copy: ChapterData = ch8.duplicate(true) as ChapterData
	copy.title = "Mutated"
	_check(ch8.title != "Mutated", "duplicate(true) must not mutate shared ChapterData")


func _test_progress_store() -> void:
	var store := ProgressStore.new(TEST_SAVE_PATH, 12)
	store.reset(true)

	# Missing file recovery.
	_check(not store.load_store(), "Missing save file should return false and keep defaults")
	_check(store.last_chapter_index == 0 and not store.muted and store.get_visited_count() == 0, "Defaults must be clean after missing load")

	# Round-trip save #1 then save #2 (so #1 moves to .bak).
	store.mark_visited("ch01_welcome", false)
	store.set_last_chapter_index(2, false)
	store.set_muted(false, false)
	_check(store.save() == OK, "First atomic save failed")

	store.mark_visited("ch05_avabhasini", false)
	store.mark_visited("ch05_avabhasini", false) # dedupe check
	store.set_last_chapter_index(4, false)
	store.set_muted(true, false)
	_check(store.save() == OK, "Second atomic save failed")
	_check(FileAccess.file_exists(TEST_SAVE_PATH), "Primary progress file missing")
	_check(FileAccess.file_exists(TEST_SAVE_PATH + ".bak"), "Backup progress file missing")

	var reloaded := ProgressStore.new(TEST_SAVE_PATH, 12)
	_check(reloaded.load_store(), "Reloading valid save failed")
	_check(reloaded.get_visited_count() == 2, "Visited dedupe failed: %d" % reloaded.get_visited_count())
	_check(reloaded.is_visited("ch05_avabhasini"), "Missing visited ch05_avabhasini")
	_check(reloaded.last_chapter_index == 4, "last_chapter_index mismatch: %d" % reloaded.last_chapter_index)
	_check(reloaded.muted, "muted flag mismatch")

	# Corrupt primary -> must recover from .bak.
	var f := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	f.store_string("[meta]\nversion=999\nbroken{{{")
	f.close()
	var bak_recovery := ProgressStore.new(TEST_SAVE_PATH, 12)
	_check(bak_recovery.load_store(), "Should recover from .bak when primary corrupt")
	_check(bak_recovery.last_chapter_index == 2 and not bak_recovery.muted, "Backup data mismatch")

	# Corrupt both primary and .bak -> must recover cleanly to defaults.
	var f2 := FileAccess.open(TEST_SAVE_PATH + ".bak", FileAccess.WRITE)
	f2.store_string("not-a-valid-config")
	f2.close()
	var full_reset := ProgressStore.new(TEST_SAVE_PATH, 12)
	_check(not full_reset.load_store(), "Should return false when both primary and .bak corrupt")
	_check(full_reset.get_visited_count() == 0 and full_reset.last_chapter_index == 0 and not full_reset.muted, "Defaults failed after full corruption")

	# Newer version refusal.
	var f3 := FileAccess.open(TEST_SAVE_PATH, FileAccess.WRITE)
	f3.store_string("[meta]\nversion=99\n[progress]\nvisited_chapters=[\"ch01_welcome\"]\nlast_chapter_index=3\nmuted=true\n")
	f3.close()
	var future_cfg := ProgressStore.new(TEST_SAVE_PATH, 12)
	_check(not future_cfg.load_store(), "Should refuse save from newer schema version")

	store.reset(true)


func _test_chapter_director() -> void:
	var store_cleanup := ProgressStore.new(TEST_SAVE_PATH, 12)
	store_cleanup.reset(true)

	var director := ChapterDirector.new()
	director.progress_path = TEST_SAVE_PATH
	director.persist_progress = true
	director.event_cooldown_sec = 2.0
	director.initialize(TEST_SAVE_PATH)

	# Connect listeners twice via connect_listener_once -> must yield 1 connection each.
	_chapter_events.clear()
	_station_events.clear()
	_explanation_events.clear()
	ChapterDirector.connect_listener_once(director.chapter_changed, _on_chapter_changed)
	ChapterDirector.connect_listener_once(director.chapter_changed, _on_chapter_changed)
	ChapterDirector.connect_listener_once(director.station_requested, _on_station_requested)
	ChapterDirector.connect_listener_once(director.station_requested, _on_station_requested)
	ChapterDirector.connect_listener_once(director.explanation_requested, _on_explanation_requested)
	ChapterDirector.connect_listener_once(director.explanation_requested, _on_explanation_requested)

	_check(director.chapter_changed.get_connections().size() == 1, "Duplicate chapter_changed connection")
	_check(director.station_requested.get_connections().size() == 1, "Duplicate station_requested connection")
	_check(director.explanation_requested.get_connections().size() == 1, "Duplicate explanation_requested connection")

	_check(director.select_chapter(0, true), "select_chapter(0, true) failed")
	_check(not director.select_chapter(0, false), "Selecting current chapter without force should return false")
	_check(director.next_chapter(), "next_chapter() should advance to index 1")
	_check(director.get_current_index() == 1, "Expected index 1")
	_check(director.prev_chapter(), "prev_chapter() should return to index 0")
	_check(director.select_chapter(11), "select_chapter(11) failed")
	_check(not director.next_chapter(), "next_chapter() past 11 must return false")
	_check(director.go_hub(), "go_hub() failed")
	_check(director.get_current_index() == 0, "Expected hub index 0")
	_check(director.is_chapter_visited(1) and director.is_chapter_visited(11), "Visited chapters not recorded")

	_check(_chapter_events.size() == 5, "Expected 5 chapter_changed events, got %d" % _chapter_events.size())
	_check(_station_events.size() == 5, "Expected 5 station_requested events, got %d" % _station_events.size())

	# Cooldown throttling (>= 2.0s per event_id).
	_check(director.request_explanation("enter_near"), "First enter_near explanation should emit")
	_check(not director.request_explanation("enter_near"), "Rapid second enter_near must be throttled")
	_check(director.request_explanation("explode_open"), "Different event_id must not be blocked by enter_near cooldown")
	_check(_explanation_events.size() == 2, "Expected 2 explanation events, got %d" % _explanation_events.size())

	director.set_muted(true)
	_check(director.is_muted(), "Director mute state should be true")
	director.free()
	store_cleanup.reset(true)
