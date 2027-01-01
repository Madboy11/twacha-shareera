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
	# 1. SceneCatalog checks
	_check(SceneCatalog.DEMO_MODE_ENABLED, "DEMO_MODE_ENABLED must be true on demo branch")
	_check(SceneCatalog.get_count() == 12, "Catalog keeps all 12 entries for hub display")
	_check(SceneCatalog.get_available_count() == 2, "Exactly 2 chapters available in demo")
	_check(SceneCatalog.get_max_available_index() == 1, "Max available index is 1 (Scene 2)")

	for i: int in 12:
		var expected: bool = i <= 1
		_check(SceneCatalog.is_chapter_available(i) == expected, "is_chapter_available(%d) == %s" % [i, str(expected)])
		_check(SceneCatalog.is_available(SceneCatalog.get_scene(i)) == expected, "is_available(scene %d) == %s" % [i, str(expected)])

	var spoofed: Dictionary = {
		"id": "ch05_avabhasini",
		"scene_path": "res://scenes/main.tscn",
		"available": true,
	}
	_check(not SceneCatalog.is_available(spoofed), "Spoofed available=true dict for ch05 must be rejected")

	# 2. MainScene + ChapterDirector + BodyLabels + ChapterControls checks
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load scenes/main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	var dir_node := main.get_node("ChapterDirector") as ChapterDirector
	dir_node.progress_path = "user://test_demo_lock_progress.cfg"
	dir_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var labels: BodyLabels = main.body_labels
	var controls: ChapterControls = main.chapter_controls

	_check(director.get_current_index() == 0, "Starts on Scene 01")
	_check(director.get_available_chapter_count() == 2, "Director reports 2 available chapters")
	_check(director.get_max_available_index() == 1, "Director max available index is 1")
	_check(director.has_next_chapter(), "Scene 01 has next chapter (Scene 02)")
	_check(not director.has_prev_chapter(), "Scene 01 has no prev chapter")
	_check(main.floating_body.visible and labels.visible, "Scene 01 hub visible")
	_check(not controls.visible, "Scene 01 hides ChapterControls")

	# Verify all 12 BodyLabels exist, 03..12 show Coming soon and reject selection
	labels.set_reveal_immediate(true)
	_check(labels.get_hit_areas().size() == 12, "Hub displays all 12 cards")
	var selected_signals: Array[int] = []
	labels.chapter_selected.connect(func(idx: int) -> void: selected_signals.append(idx))

	for i: int in range(2, 12):
		var tag_txt: String = labels._label_tags[i].text
		_check(tag_txt == "Coming soon", "Locked card %d idle tag == 'Coming soon' (got '%s')" % [i + 1, tag_txt])
		labels.set_hovered_index(i)
		var hover_txt: String = labels._label_tags[i].text
		_check(hover_txt == "Locked • Coming soon", "Locked card %d hover tag == 'Locked • Coming soon' (got '%s')" % [i + 1, hover_txt])
		labels.select_chapter(i)
		labels.set_selected_index(i)
		_check(director.get_current_index() == 0, "Clicking locked card %d does not leave Scene 01" % (i + 1))
		_check(not director.select_chapter(i, true), "select_chapter(%d, true) rejected" % i)
		_check(director.get_current_index() == 0, "Current index stays 0 after rejected select_chapter(%d)" % i)
		main._on_chapter_selected(i)
		_check(director.get_current_index() == 0, "_on_chapter_selected(%d) rejected" % i)

	_check(selected_signals.is_empty(), "No chapter_selected emitted for locked cards 03..12")
	_check(labels.get_selected_index() == 0, "BodyLabels selected index stays 0")

	# Select Scene 02 via BodyLabels
	labels.set_hovered_index(1)
	_check(labels._label_tags[1].text == "Click / Trigger to open", "Scene 02 hover tag invites opening")
	labels.select_chapter(1)
	await process_frame
	_check(selected_signals == [1], "BodyLabels emitted chapter_selected(1)")
	_check(director.get_current_index() == 1, "Opened Scene 02")
	_check(main.kshira_santana.visible and main.shloka_panel.visible, "Scene 02 props visible")
	_check(controls.visible, "Scene 02 shows ChapterControls")
	_check(controls.chapter_badge.text.contains("02 / 02"), "Badge shows 02 / 02 (got '%s')" % controls.chapter_badge.text)
	_check(controls.chapter_badge.text.contains("DEMO"), "Badge contains DEMO (got '%s')" % controls.chapter_badge.text)
	_check(not director.has_next_chapter(), "Scene 02 has no next chapter in demo")
	_check(director.has_prev_chapter(), "Scene 02 has prev chapter (Scene 01)")

	# Block advancing beyond Scene 02 via every navigation hook
	_check(not director.next_chapter(), "director.next_chapter() blocked on Scene 02")
	_check(not controls.press_button("next"), "ChapterControls Next button blocked on Scene 02")
	main._on_rig_shortcut_action("next")
	main._on_summary_layer_selected(0)
	for i: int in range(2, 12):
		_check(not director.select_chapter(i), "select_chapter(%d) blocked from Scene 02" % i)
	_check(director.get_current_index() == 1, "Remains on Scene 02 after all forward/jump attempts")

	# Progress restore pointing to locked Scene 08 falls back to Scene 01
	director.get_progress_store().set_last_chapter_index(7, false)
	_check(director.restore_last_chapter(), "restore_last_chapter() succeeds via fallback")
	_check(director.get_current_index() == 0, "restore_last_chapter() from locked index 7 returns to Scene 01")

	# Back & forth between 1 and 2 via controls/director
	_check(controls.press_button("hub") or director.get_current_index() == 0, "Hub reachable")
	_check(director.next_chapter() and director.get_current_index() == 1, "Can reopen Scene 02")
	_check(director.prev_chapter() and director.get_current_index() == 0, "Can return to Scene 01")

	main.queue_free()
	await process_frame

	# 3. Environment variable override checks (TWACHA_CHAPTER=5 -> 0, TWACHA_CHAPTER=2 -> 1)
	OS.set_environment("TWACHA_CHAPTER", "5")
	var main_locked := packed.instantiate() as MainScene
	var dir_locked := main_locked.get_node("ChapterDirector") as ChapterDirector
	dir_locked.progress_path = "user://test_demo_lock_progress.cfg"
	dir_locked.persist_progress = false
	root.add_child(main_locked)
	await process_frame
	_check(main_locked.chapter_director.get_current_index() == 0, "TWACHA_CHAPTER=5 falls back to Scene 01")
	main_locked.queue_free()
	await process_frame

	OS.set_environment("TWACHA_CHAPTER", "2")
	var main_ch2 := packed.instantiate() as MainScene
	var dir_ch2 := main_ch2.get_node("ChapterDirector") as ChapterDirector
	dir_ch2.progress_path = "user://test_demo_lock_progress.cfg"
	dir_ch2.persist_progress = false
	root.add_child(main_ch2)
	await process_frame
	_check(main_ch2.chapter_director.get_current_index() == 1, "TWACHA_CHAPTER=2 opens Scene 02")
	main_ch2.queue_free()
	await process_frame

	OS.set_environment("TWACHA_CHAPTER", "")
	var cleanup_store := ProgressStore.new("user://test_demo_lock_progress.cfg", 12)
	cleanup_store.reset(true)

	print("DEMO LOCK TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)
