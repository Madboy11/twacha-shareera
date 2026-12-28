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
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load scenes/main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	# Use isolated temp progress file so tests do not touch user's real progress.cfg.
	main.get_node("ChapterDirector").progress_path = "user://test_task8_progress.cfg"
	main.get_node("ChapterDirector").persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var labels: BodyLabels = main.body_labels
	var body: FloatingBody = main.floating_body
	var skin: SkinLayerBlock = main.skin_layer_block
	var vrihi: VrihiDisplay = main.vrihi_display
	var kshira: KshiraSantanaProp = main.kshira_santana
	var scroll: ShlokaScrollPanel = main.shloka_panel
	var gallery: DiseaseGalleryPanel = main.disease_gallery
	var board: StationTextBoard = main.station_board
	var controls: ChapterControls = main.chapter_controls
	var rig: VRRig = main.vr_rig

	_check(director.get_chapter_count() == 12, "Director loads 12 chapters")
	_check(rig.room_bounds.size.x >= 9.0 and rig.obstacle_rects.size() >= 6, "Lab room bounds and furniture obstacles configured")

	# --- Scene 01: Welcome ---
	_check(director.get_current_index() == 0, "Starts on Scene 01")
	_check(body.visible, "Ch01 FloatingBody visible")
	_check(labels.visible, "Ch01 BodyLabels visible node")
	_check(not skin.visible and not vrihi.visible and not kshira.visible, "Ch01 hides other station props")
	_check(not scroll.visible and not gallery.visible and not controls.visible, "Ch01 hides scroll/gallery/controls")
	_check(labels.is_index_visited(0), "Ch01 marked visited in BodyLabels")
	labels.set_reveal_immediate(true)
	var ch01_areas: Array[Area3D] = labels.get_hit_areas()
	_check(ch01_areas.size() == 12, "Ch01 has 12 clickable BodyLabels hit areas")
	var active_count: int = 0
	for a: Area3D in ch01_areas:
		if a.collision_layer == 16 and a.monitorable:
			active_count += 1
	_check(active_count == 12, "Ch01 all 12 BodyLabels active on layer 5 (got %d)" % active_count)

	# --- Reactive proximity event check on Ch01 ---
	var cue_events: Array[String] = []
	director.explanation_requested.connect(func(ev_id: String, _txt: String) -> void: cue_events.append(ev_id))
	body.settled_near.emit()
	await process_frame
	_check("enter_near" in cue_events, "settled_near triggers enter_near reactive cue")

	# --- Scene 02: Intro + Kshira-Santana ---
	director.select_chapter(1)
	await process_frame
	_check(body.visible, "Ch02 keeps FloatingBody visible")
	_check(kshira.visible and kshira.get_layer_count() == 3, "Ch02 shows animated 3-layer Kshira-Santana prop")
	_check(scroll.visible and not scroll.is_scroll_mode, "Ch02 shows compact Sanskrit shloka card")
	_check(controls.visible and not labels.visible, "Ch02 shows ChapterControls and hides BodyLabels")
	_check(not gallery.visible, "Ch02 hides DiseaseGalleryPanel")
	_check(labels.is_index_visited(1), "Ch02 marked visited")
	var ch02_blocked: int = 0
	for a: Area3D in labels.get_hit_areas():
		if a.collision_layer != 0 or a.monitorable:
			ch02_blocked += 1
	_check(ch02_blocked == 0, "Ch02 disables ALL BodyLabels layer 5 collisions (got %d)" % ch02_blocked)
	_check(audio.get_active_channel() == "shloka", "Ch02 starts shloka audio channel (got '%s')" % audio.get_active_channel())

	# Verify Kshira phase animation moves cream layers
	kshira.set_cycle_phase(0.0)
	var s3_low: float = kshira._santana_layers[2].position.y
	kshira.set_cycle_phase(0.32)
	var s3_high: float = kshira._santana_layers[2].position.y
	_check(s3_high > s3_low + 0.05, "Kshira-Santana cream layer lifts (low=%.3f high=%.3f)" % [s3_low, s3_high])

	# --- Scene 03: Seven Layers + Scroll ---
	director.select_chapter(2)
	await process_frame
	_check(not body.visible and not kshira.visible and not vrihi.visible, "Ch03 hides Ch01/02/04 props")
	_check(skin.visible and skin.get_layer_count() == 7, "Ch03 shows SkinLayerBlock (7 layers)")
	_check(scroll.visible and scroll.is_scroll_mode, "Ch03 shows parchment scroll mode")
	_check(board.visible, "Ch03 shows numbered 1..7 layer strip")
	_check("explode_open" in cue_events, "Ch03 staged lift emits explode_open reactive cue")
	_check(audio.get_active_channel() == "shloka", "Ch03 starts shloka audio channel (got '%s')" % audio.get_active_channel())

	# --- Scene 04: Vrihi Pramana ---
	director.select_chapter(3)
	await process_frame
	_check(not skin.visible and not scroll.visible and not kshira.visible, "Ch04 hides SkinLayerBlock/Scroll/Kshira")
	_check(vrihi.visible and vrihi.get_divisions() == 18 and vrihi.get_grain_count() == 1, "Ch04 shows 1/18 VrihiDisplay")
	_check(board.visible, "Ch04 shows Vrihi Pramana flow card")
	_check("vrihi_sliced" in cue_events, "Ch04 slice reveal emits vrihi_sliced reactive cue")
	_check(audio.get_active_channel() == "narration", "Ch04 starts narration audio channel (got '%s')" % audio.get_active_channel())

	# Return to Hub (Ch 01) and verify visited dots persist for Ch 01..04
	director.go_hub()
	await process_frame
	_check(labels.visible and body.visible and not controls.visible, "Returning to Hub restores BodyLabels & hides controls")
	for i: int in 4:
		_check(labels.is_index_visited(i), "Visited dot retained for chapter index %d" % i)
	_check(not labels.is_index_visited(11), "Unvisited chapter 12 has no visited dot yet")

	# Verify KEY_M is reconciled (does NOT toggle info panel in VRRig)
	var before_info: bool = rig.is_info_panel_open()
	var ev_m := InputEventKey.new()
	ev_m.pressed = true
	ev_m.keycode = KEY_M
	rig._unhandled_input(ev_m)
	_check(rig.is_info_panel_open() == before_info, "VRRig no longer toggles info panel on KEY_M")

	var ev_tab := InputEventKey.new()
	ev_tab.pressed = true
	ev_tab.keycode = KEY_TAB
	rig._unhandled_input(ev_tab)
	_check(rig.is_info_panel_open() != before_info, "VRRig still toggles info panel on KEY_TAB")

	audio.stop_all()
	main.free()
	print("TASK-8 SCENES 01-04 TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
