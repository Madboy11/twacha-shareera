extends SceneTree

const UI_LAYER_BIT: int = 16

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
		print("FAIL: " + msg)


func _run_all() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load scenes/main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = "user://test_task17_progress.cfg"
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var skin: SkinLayerBlock = main.skin_layer_block
	var gallery: DiseaseGalleryPanel = main.disease_gallery
	var controls: ChapterControls = main.chapter_controls
	var table: SummaryTablePanel = main.summary_table
	var scroll: ShlokaScrollPanel = main.shloka_panel

	var picked_events: Array[int] = []
	skin.layer_picked.connect(func(idx: int) -> void: picked_events.append(idx))

	# --- 1. Scenes 05-11: STRICT single-Kala selection lock ---
	for ch_idx: int in range(4, 11):
		var expected_kala: int = ch_idx - 4
		director.select_chapter(ch_idx)
		await process_frame

		_check(skin.is_selection_locked(), "Ch%02d locks SkinLayerBlock selection" % (ch_idx + 1))
		_check(skin.get_locked_layer_index() == expected_kala, "Ch%02d locked_layer_index == %d" % [ch_idx + 1, expected_kala])
		_check(skin.get_focus_layer() == expected_kala, "Ch%02d focus_layer == %d" % [ch_idx + 1, expected_kala])
		_check(not skin.is_hover_pill_visible(), "Ch%02d hides hover info pill when locked" % (ch_idx + 1))

		for l_idx: int in 7:
			var slab_area: Area3D = skin.get_slab_hit_area(l_idx)
			var tag_area: Area3D = skin.get_tag_hit_area(l_idx)
			var should_enable: bool = (l_idx == expected_kala)
			var expected_col_layer: int = UI_LAYER_BIT if should_enable else 0

			_check(slab_area != null and slab_area.collision_layer == expected_col_layer and slab_area.monitorable == should_enable,
				"Ch%02d slab %d collision_layer=%d monitorable=%s" % [ch_idx + 1, l_idx, expected_col_layer, str(should_enable)])
			_check(tag_area != null and tag_area.collision_layer == expected_col_layer and tag_area.monitorable == should_enable,
				"Ch%02d tag %d collision_layer=%d monitorable=%s" % [ch_idx + 1, l_idx, expected_col_layer, str(should_enable)])
			_check(skin.is_layer_selectable(l_idx) == should_enable,
				"Ch%02d is_layer_selectable(%d) == %s" % [ch_idx + 1, l_idx, str(should_enable)])

		# Attempt hovering and picking every NON-active layer -> zero focus change, zero signal, zero pill.
		picked_events.clear()
		for other_idx: int in 7:
			if other_idx == expected_kala:
				continue
			skin.set_hovered_layer(other_idx)
			_check(skin._hovered_layer == -1, "Ch%02d ignores hover on non-active layer %d" % [ch_idx + 1, other_idx])
			_check(not skin.is_hover_pill_visible(), "Ch%02d keeps pill hidden on rejected hover %d" % [ch_idx + 1, other_idx])
			skin.pick_layer(other_idx)
		_check(picked_events.is_empty(), "Ch%02d emits zero layer_picked for all 6 non-active layers" % (ch_idx + 1))
		_check(skin.get_focus_layer() == expected_kala, "Ch%02d keeps focus_layer locked on %d" % [ch_idx + 1, expected_kala])

		# Clicking the ACTIVE locked layer emits signal and keeps focus on active Kala (never un-isolates).
		skin.set_hovered_layer(expected_kala)
		_check(skin._hovered_layer == expected_kala, "Ch%02d allows hover on active Kala %d" % [ch_idx + 1, expected_kala])
		_check(not skin.is_hover_pill_visible(), "Ch%02d still suppresses Scene 03/12 hover pill while locked" % (ch_idx + 1))
		skin.pick_layer(expected_kala)
		await process_frame
		_check(picked_events.size() == 1 and picked_events[0] == expected_kala, "Ch%02d allows pick on active Kala %d" % [ch_idx + 1, expected_kala])
		_check(skin.get_focus_layer() == expected_kala, "Ch%02d retains focus on active Kala after clicking it" % (ch_idx + 1))

		# Check dimmed non-active tag targets vs active tag target.
		var other_sample: int = (expected_kala + 1) % 7
		_check(skin._tag_target_label_col[other_sample].r < 0.50, "Ch%02d dims non-active tag text" % (ch_idx + 1))
		_check(skin._tag_target_scale[other_sample] < 1.0, "Ch%02d slightly shrinks muted tag" % (ch_idx + 1))
		_check(skin._tag_target_scale[expected_kala] >= 1.08, "Ch%02d enlarges active locked tag" % (ch_idx + 1))

	# --- 2. Scene 03 (scroll_layers): Unlocked 7-layer picking + Hover Info Pill ---
	director.select_chapter(2)
	await process_frame
	_check(not skin.is_selection_locked(), "Ch03 unlocks SkinLayerBlock")
	var expected_pills: Array[String] = [
		"Layer 1/7 • 1/18 Vrihi • 2 diseases",
		"Layer 2/7 • 1/16 Vrihi • 3 diseases",
		"Layer 3/7 • 1/12 Vrihi • 3 diseases",
		"Layer 4/7 • 1/8 Vrihi • 2 diseases",
		"Layer 5/7 • 1/5 Vrihi • 2 diseases",
		"Layer 6/7 • 1 Vrihi • 5 diseases",
		"Layer 7/7 • 2 Vrihi • 3 diseases",
	]
	picked_events.clear()
	for l_idx: int in 7:
		_check(skin.get_slab_hit_area(l_idx).collision_layer == UI_LAYER_BIT, "Ch03 slab %d unlocked" % l_idx)
		_check(skin.get_tag_hit_area(l_idx).collision_layer == UI_LAYER_BIT, "Ch03 tag %d unlocked" % l_idx)
		skin.set_hovered_layer(l_idx)
		_check(skin.is_hover_pill_visible(), "Ch03 hover pill visible on layer %d" % l_idx)
		_check(skin.get_hover_pill_text() == expected_pills[l_idx], "Ch03 hover pill text layer %d == '%s' (got '%s')" % [l_idx, expected_pills[l_idx], skin.get_hover_pill_text()])
		skin.pick_layer(l_idx)
	_check(picked_events.size() == 7, "Ch03 allows picking all 7 layers")
	skin.set_hovered_layer(-1)
	_check(not skin.is_hover_pill_visible(), "Ch03 hides hover pill when unhovered")

	# --- 3. Scene 12 (summary): Unlocked 7-layer picking + Hover Info Pill + jump ---
	director.select_chapter(11)
	await process_frame
	_check(not skin.is_selection_locked(), "Ch12 unlocks SkinLayerBlock")
	for l_idx: int in 7:
		_check(skin.get_slab_hit_area(l_idx).collision_layer == UI_LAYER_BIT, "Ch12 slab %d unlocked" % l_idx)
		_check(skin.get_tag_hit_area(l_idx).collision_layer == UI_LAYER_BIT, "Ch12 tag %d unlocked" % l_idx)
	skin.set_hovered_layer(5)
	_check(skin.is_hover_pill_visible() and skin.get_hover_pill_text() == expected_pills[5], "Ch12 hover pill works on Rohini")
	skin.pick_layer(5)
	await process_frame
	_check(director.get_current_index() == 9 and skin.is_selection_locked() and skin.get_locked_layer_index() == 5,
		"Ch12 click layer 6 jumps to Ch10 and locks Rohini")

	# --- 4. Smooth exponential lerp checks (no instant jumps on animate=true) ---
	skin.set_explode(0.0, false)
	skin.set_explode(1.0, true)
	var immediately_after: float = skin.get_explode()
	_check(immediately_after < 0.15, "Explode does NOT snap immediately on animate=true (got %.3f)" % immediately_after)
	await create_timer(0.18).timeout
	var mid_explode: float = skin.get_explode()
	_check(mid_explode > 0.25 and mid_explode < 0.96, "Explode glides smoothly mid-flight (got %.3f)" % mid_explode)
	# Interrupt mid-flight rapidly -> reverses cleanly without snapping.
	skin.set_explode(0.0, true)
	var before_reverse: float = skin.get_explode()
	await create_timer(0.20).timeout
	_check(skin.get_explode() < before_reverse and skin.get_explode() > 0.02, "Rapid Explode reverse interrupts smoothly")

	# Smooth focus/ghost shader lerp.
	skin.set_selection_locked(false, -1)
	skin.set_focus_layer(0, false)
	skin.set_focus_layer(4, true)
	_check(skin._layer_pulse_cur[4] < 0.3, "Vedini pulse lerps smoothly instead of snapping")
	_check(skin._layer_ghost_alpha_cur[0] > 0.25, "Ghosted layer alpha fades smoothly instead of snapping")
	await create_timer(0.42).timeout
	_check(skin._layer_pulse_cur[4] > 0.95, "Vedini pulse converges smoothly to full intensity")
	_check(skin._layer_ghost_alpha_cur[0] < 0.18, "Ghosted layer alpha converges smoothly to x-ray value")

	# Smooth light crossfade between chapters.
	director.select_chapter(4) # cyan-emerald palette
	await create_timer(0.55).timeout
	var col_ch05: Color = main.chamber_bottom_light.light_color
	director.select_chapter(5) # crimson-coral palette
	var col_ch06_t0: Color = main.chamber_bottom_light.light_color
	_check(absf(col_ch06_t0.r - col_ch05.r) < 0.08, "Chamber light does NOT snap immediately on chapter change")
	await create_timer(0.55).timeout
	_check(main.chamber_bottom_light.light_color.r > col_ch05.r + 0.45, "Chamber light smoothly crossfades to crimson-coral palette")

	# Smooth DiseaseGalleryPanel hover & zoom lerp.
	gallery.set_hovered_card(0)
	var g_root0: Node3D = gallery._card_records[0]["root"] as Node3D
	_check(g_root0.scale.x < 1.02, "Gallery card hover scale lerps smoothly")
	await create_timer(0.25).timeout
	_check(g_root0.scale.x > 1.03, "Gallery card hover scale settles smoothly")
	gallery.open_zoom(0, false)
	_check(gallery.is_zoomed() and gallery._zoom_card_pivot.scale.x < 0.4, "Gallery zoom opens smoothly")
	await create_timer(0.32).timeout
	_check(gallery._zoom_card_pivot.scale.x > 0.96, "Gallery zoom settles at 1.0")
	gallery.close_zoom(false)
	await create_timer(0.28).timeout
	_check(not gallery.zoom_overlay.visible, "Gallery zoom closes smoothly and hides")

	# Smooth ChapterControls hover lerp.
	controls.set_hovered_button("explode")
	var btn_root: Node3D = controls._buttons["explode"]["root"] as Node3D
	_check(btn_root.scale.x < 1.02, "ChapterControls button hover lerps smoothly")
	await create_timer(0.22).timeout
	_check(btn_root.scale.x > 1.045, "ChapterControls button hover settles smoothly")

	# Smooth SummaryTablePanel row transition & idle settle.
	director.select_chapter(11)
	await process_frame
	table.set_active_layer(2)
	_check(table._row_styles_animating, "SummaryTablePanel animates active row transition")
	await create_timer(0.65).timeout
	_check(not table._row_styles_animating, "SummaryTablePanel settles cleanly to idle (UPDATE_DISABLED-ready)")

	# Smooth ShlokaScrollPanel open/close lerp.
	scroll.set_open(true, false)
	_check(scroll.display_root.scale.x < 0.4, "ShlokaScrollPanel opens smoothly")
	await create_timer(0.32).timeout
	_check(scroll.display_root.scale.x > 0.96, "ShlokaScrollPanel settles open at 1.0")
	scroll.set_open(false, false)
	await create_timer(0.32).timeout
	_check(not scroll.visible, "ShlokaScrollPanel closes smoothly and hides")

	audio.stop_all()
	main.free()
	print("TASK-17 LOCKED KALA & LERP TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
