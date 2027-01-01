extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + msg)


func _run_all() -> void:
	_check(SceneCatalog.DEMO_MODE_ENABLED, "DEMO_MODE_ENABLED must be true")
	_check(SceneCatalog.get_count() == 12, "Catalog keeps all 12 entries")
	_check(SceneCatalog.get_available_count() == 2, "Exactly 2 chapters available")
	_check(SceneCatalog.get_max_available_index() == 1, "Max available index is 1")

	for i: int in 12:
		var expected: bool = i <= 1
		_check(SceneCatalog.is_chapter_available(i) == expected, "is_chapter_available(%d)" % i)
		_check(SceneCatalog.is_available(SceneCatalog.get_scene(i)) == expected, "is_available(%d)" % i)

	_check(not SceneCatalog.is_available({"id": "ch05_avabhasini", "scene_path": "res://scenes/main.tscn", "available": true}), "Spoofed ch05 rejected")

	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	var dir_node := main.get_node("ChapterDirector") as ChapterDirector
	dir_node.progress_path = "user://test_demo_v100_progress.cfg"
	dir_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var labels: BodyLabels = main.body_labels
	var controls: ChapterControls = main.chapter_controls

	_check(director.get_current_index() == 0, "Starts on Scene 01")
	_check(main.floating_body.visible and labels.visible, "Scene 01 visible")
	_check(not controls.visible, "Scene 01 hides ChapterControls")

	labels.set_reveal_immediate(true)
	var emitted: Array[int] = []
	labels.chapter_selected.connect(func(idx: int) -> void: emitted.append(idx))

	for i: int in range(2, 12):
		_check(labels._label_tags[i].text == "Coming soon", "Card %d idle tag" % (i + 1))
		labels.set_hovered_index(i)
		_check(labels._label_tags[i].text == "Locked • Coming soon", "Card %d hover tag" % (i + 1))
		labels.select_chapter(i)
		labels.set_selected_index(i)
		_check(not director.select_chapter(i, true), "select_chapter(%d, true) blocked" % i)
		main._on_chapter_selected(i)
		_check(director.get_current_index() == 0, "Stays on Scene 01 after locked card %d" % (i + 1))

	_check(emitted.is_empty(), "No chapter_selected emitted for locked cards")
	labels.select_chapter(1)
	await process_frame
	_check(emitted == [1] and director.get_current_index() == 1, "Scene 02 opens cleanly")
	_check(main.kshira_santana.visible and main.shloka_panel.visible, "Scene 02 props visible")
	_check(controls.chapter_badge.text.contains("02 / 02") and controls.chapter_badge.text.contains("DEMO"), "Badge shows 02 / 02 DEMO (got '%s')" % controls.chapter_badge.text)
	_check(not director.next_chapter() and not controls.press_button("next"), "Next blocked on Scene 02")
	_check(director.prev_chapter() and director.get_current_index() == 0, "Prev returns to Scene 01")

	director.get_progress_store().set_last_chapter_index(7, false)
	_check(director.restore_last_chapter() and director.get_current_index() == 0, "Locked restore falls back to Scene 01")
	main.queue_free()
	await process_frame

	OS.set_environment("TWACHA_CHAPTER", "5")
	var m_locked := packed.instantiate() as MainScene
	var d_locked := m_locked.get_node("ChapterDirector") as ChapterDirector
	d_locked.progress_path = "user://test_demo_v100_progress.cfg"
	d_locked.persist_progress = false
	root.add_child(m_locked)
	await process_frame
	_check(m_locked.chapter_director.get_current_index() == 0, "TWACHA_CHAPTER=5 falls back to Scene 01")
	m_locked.queue_free()
	await process_frame

	OS.set_environment("TWACHA_CHAPTER", "")
	ProgressStore.new("user://test_demo_v100_progress.cfg", 12).reset(true)

	print("DEMO v1.0.0 LOCK TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
