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
	await _test_disease_gallery()
	await _test_chapter_controls()
	print("TASK-6 UI TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_disease_gallery() -> void:
	var packed: PackedScene = load("res://scenes/components/disease_gallery_panel.tscn") as PackedScene
	_check(packed != null, "Load disease_gallery_panel.tscn")
	if packed == null:
		return

	var gallery := packed.instantiate() as DiseaseGalleryPanel
	root.add_child(gallery)
	await process_frame

	# Hidden by default when no diseases assigned
	_check(not gallery.visible, "Gallery hidden when empty")
	_check(gallery.get_card_count() == 0, "Zero cards when empty")

	var expected_counts: Dictionary = {
		"ch05_avabhasini": 4,
		"ch06_lohita": 4,
		"ch07_shweta": 5,
		"ch08_tamra": 2,
		"ch09_vedini": 5,
		"ch10_rohini": 6,
		"ch11_mamsadhara": 4,
	}
	var total_photos: int = 0
	var all_chapters: Array[ChapterData] = SceneCatalog.get_all_chapters()
	_check(all_chapters.size() == 12, "Catalog returns 12 chapters")

	for ch: ChapterData in all_chapters:
		gallery.set_chapter_data(ch)
		await process_frame
		if expected_counts.has(ch.id):
			var exp_n: int = int(expected_counts[ch.id])
			_check(gallery.visible, "%s gallery immediately visible (no gate)" % ch.id)
			_check(gallery.get_card_count() == exp_n, "%s card count == %d (got %d)" % [ch.id, exp_n, gallery.get_card_count()])
			_check(not gallery.is_zoomed(), "%s starts unzoomed" % ch.id)

			var areas: Array[Area3D] = gallery.get_card_hit_areas()
			_check(areas.size() == exp_n, "%s hit areas count == %d" % [ch.id, exp_n])
			for i: int in exp_n:
				var tex_ar: float = gallery.get_card_texture_aspect_ratio(i)
				var quad_ar: float = gallery.get_card_image_aspect_ratio(i)
				_check(tex_ar > 0.2 and absf(tex_ar - quad_ar) < 0.01, "%s card %d preserves aspect (tex=%.3f quad=%.3f)" % [ch.id, i, tex_ar, quad_ar])
				_check(areas[i].collision_layer == 16, "%s card %d on physics layer 5 (ui)" % [ch.id, i])
				_check(gallery.get_card_label(i) == ch.disease_labels[i], "%s card %d caption verbatim" % [ch.id, i])
				total_photos += 1
		else:
			_check(not gallery.visible, "%s (no diseases) auto-hides gallery" % ch.id)
			_check(gallery.get_card_count() == 0, "%s clears cards" % ch.id)

	_check(total_photos == 30, "Total verified photos == 30 (got %d)" % total_photos)

	# Test verbatim typo preservation + zoom toggle + ray handling on Rohini (index 9)
	var rohini: ChapterData = SceneCatalog.get_chapter(9)
	gallery.set_chapter_data(rohini)
	await process_frame
	_check(gallery.get_card_label(3) == "Arbuda -Neoplasm", "Rohini verbatim Arbuda -Neoplasm")
	_check(gallery.get_card_label(4) == "Shlipada – Filariasis", "Rohini verbatim Shlipada – Filariasis")
	_check(gallery.get_card_label(5) == "Galaganda – Goitre", "Rohini verbatim Galaganda – Goitre")

	var zoomed_labels: Array[String] = []
	var closed_count: Array[int] = [0]
	gallery.photo_zoomed.connect(func(lbl: String) -> void: zoomed_labels.append(lbl))
	gallery.photo_zoom_closed.connect(func() -> void: closed_count[0] += 1)

	var rohini_areas: Array[Area3D] = gallery.get_card_hit_areas()
	_check(gallery.handle_ray_collider(rohini_areas[4], true), "Ray click opens zoom on Shlipada")
	_check(gallery.is_zoomed(), "Gallery reports zoomed after click")
	_check(gallery.get_zoomed_label() == "Shlipada – Filariasis", "Zoomed label matches Shlipada")
	_check(zoomed_labels.size() == 1 and zoomed_labels[0] == "Shlipada – Filariasis", "photo_zoomed signal emitted with label")

	gallery.face_zoom_toward(Vector3(0.4, 1.65, 2.2))

	# Switch zoom directly to card 0
	gallery.toggle_zoom(0)
	_check(gallery.get_zoomed_index() == 0 and gallery.get_zoomed_label() == "Granthi", "Zoom switches to Granthi")

	# Clicking same card closes zoom
	gallery.toggle_zoom(0)
	_check(not gallery.is_zoomed(), "Second toggle closes zoom")
	await create_timer(0.24).timeout
	_check(closed_count[0] >= 1, "photo_zoom_closed signal emitted")

	# Switching to non-disease chapter (Summary) clears & hides
	gallery.set_chapter_data(SceneCatalog.get_chapter(11))
	_check(not gallery.visible and gallery.get_card_count() == 0, "Summary chapter hides gallery")

	gallery.free()


func _test_chapter_controls() -> void:
	var packed: PackedScene = load("res://scenes/components/chapter_controls.tscn") as PackedScene
	_check(packed != null, "Load chapter_controls.tscn")
	if packed == null:
		return

	var ctrl := packed.instantiate() as ChapterControls
	root.add_child(ctrl)
	await process_frame

	var hit_areas: Array[Area3D] = ctrl.get_hit_areas()
	_check(hit_areas.size() == 10, "9 buttons + 1 slider hit areas == 10 (got %d)" % hit_areas.size())
	for a: Area3D in hit_areas:
		_check(a.collision_layer == 16, "Control %s on layer 5 (ui)" % str(a.get_meta("control_id", "")))

	var events: Array[String] = []
	ctrl.prev_pressed.connect(func() -> void: events.append("prev"))
	ctrl.next_pressed.connect(func() -> void: events.append("next"))
	ctrl.hub_pressed.connect(func() -> void: events.append("hub"))
	ctrl.explode_toggled.connect(func(ex: bool) -> void: events.append("explode:%s" % str(ex)))
	ctrl.explode_amount_changed.connect(func(amt: float) -> void: events.append("amt:%.2f" % amt))
	ctrl.rotate_requested.connect(func(dir: float) -> void: events.append("rot:%+d" % int(dir)))
	ctrl.replay_audio_pressed.connect(func() -> void: events.append("replay"))
	ctrl.reset_pose_pressed.connect(func() -> void: events.append("reset_pose"))
	ctrl.mute_toggled.connect(func(m: bool) -> void: events.append("mute:%s" % str(m)))

	# Boundary at index 0: prev disabled
	ctrl.set_chapter_state(0, 12, "Welcome")
	_check(not ctrl.press_button("prev"), "Prev disabled at chapter 0")
	_check(ctrl.press_button("next"), "Next enabled at chapter 0")
	_check(ctrl.press_button("hub"), "Hub enabled")

	# Boundary at index 11: next disabled
	ctrl.set_chapter_state(11, 12, "Summary")
	_check(not ctrl.press_button("next"), "Next disabled at chapter 11")
	_check(ctrl.press_button("prev"), "Prev enabled at chapter 11")

	# Mid-chapter toggles + rotate + replay
	ctrl.set_chapter_state(4, 12, "Avabhasini")
	ctrl.press_button("explode")
	_check(ctrl.is_exploded(), "Explode toggled ON")
	ctrl.press_button("explode")
	_check(not ctrl.is_exploded(), "Explode toggled OFF")
	ctrl.press_button("rot_left")
	ctrl.press_button("rot_right")
	ctrl.press_button("replay")
	ctrl.press_button("mute")
	_check(ctrl.is_muted(), "Mute toggled ON")

	# Slider ray click test (center = 50%)
	var slider_area: Area3D = null
	for a: Area3D in hit_areas:
		if str(a.get_meta("control_id", "")) == "explode_slider":
			slider_area = a
			break
	_check(slider_area != null, "Explode slider Area3D exists")
	if slider_area != null:
		ctrl.handle_ray_collider(slider_area, true, Vector3(0.0, 0.0, 0.0))
		_check(absf(ctrl.get_explode_amount() - 0.5) < 0.01, "Slider center sets 0.50 (got %.3f)" % ctrl.get_explode_amount())

	# Custom Scene 5 button label check
	ctrl.set_next_button_label("Next Laye")
	ctrl.set_next_button_label("")

	# Desktop keyboard shortcut check (N, P, H, E, M, Space, [, ], 0)
	var key_tests: Array[int] = [KEY_N, KEY_P, KEY_H, KEY_E, KEY_M, KEY_SPACE, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_0]
	var prev_count: int = events.size()
	for kc: int in key_tests:
		var ev := InputEventKey.new()
		ev.pressed = true
		ev.keycode = kc as Key
		ctrl._unhandled_input(ev)
	_check(events.size() >= prev_count + 9, "All desktop hotkeys fired events (delta=%d)" % (events.size() - prev_count))

	# Verify core signal tokens observed
	for req: String in ["next", "hub", "prev", "explode:true", "explode:false", "rot:-1", "rot:+1", "reset_pose", "replay", "mute:true", "mute:false", "amt:0.50"]:
		_check(req in events, "Observed event token '%s'" % req)

	ctrl.free()
