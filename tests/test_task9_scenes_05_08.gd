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
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = "user://test_task9_progress.cfg"
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var main_id: int = main.get_instance_id()
	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var labels: BodyLabels = main.body_labels
	var body: FloatingBody = main.floating_body
	var skin: SkinLayerBlock = main.skin_layer_block
	var vrihi: VrihiDisplay = main.vrihi_display
	var scroll: ShlokaScrollPanel = main.shloka_panel
	var gallery: DiseaseGalleryPanel = main.disease_gallery
	var controls: ChapterControls = main.chapter_controls

	var cue_events: Array[String] = []
	director.explanation_requested.connect(func(ev_id: String, _txt: String) -> void: cue_events.append(ev_id))

	# --- Scene 05: Avabhasini (1/18, Layer 1, Forceps ON, 4 disease cards) ---
	director.select_chapter(4)
	await process_frame
	var ch05: ChapterData = director.get_chapter(4)
	_check(main.get_instance_id() == main_id, "Ch05 zero scene reload")
	_check(not body.visible and not labels.visible, "Ch05 hides hub body and labels")
	_check(skin.visible and skin.get_focus_layer() == 0, "Ch05 focuses Layer 1 (index 0)")
	_check(skin.is_forceps_visible() and skin.get_forceps_layer() == 0, "Ch05 shows surgical forceps on Layer 1")
	_check(vrihi.visible and vrihi.get_divisions() == 18 and vrihi.get_grain_count() == 1, "Ch05 shows 1/18 VrihiDisplay")
	_check(scroll.visible and not scroll.is_scroll_mode, "Ch05 shows compact shloka card")
	_check("प्रथमाऽवभासिनी" in ch05.shloka_text, "Ch05 verbatim shloka preserved")
	var next_lbl_ch05: Label3D = controls._buttons["next"]["label"] as Label3D
	_check(controls.visible and next_lbl_ch05.text == "Next Laye", "Ch05 verbatim Next Laye button preserved (got '%s')" % next_lbl_ch05.text)
	_check(gallery.visible and gallery.get_card_count() == 4, "Ch05 gallery immediately visible with 4 cards")
	_check(not gallery.is_zoomed(), "Ch05 gallery starts unzoomed (no blur/gate)")
	_check(gallery.get_card_label(0) == "Sidhma" and gallery.get_card_label(1) == "Sidhma" and gallery.get_card_label(2) == "Sidhma", "Ch05 Sidhma x3 captions")
	_check(gallery.get_card_label(3) == "Padmakantaka", "Ch05 Padmakantaka caption")
	_check(audio.get_active_channel() == "shloka", "Ch05 plays shloka channel (got '%s')" % audio.get_active_channel())
	_check("layer_isolated" in cue_events, "Ch05 emits layer_isolated cue")
	_check("vrihi_sliced" in cue_events, "Ch05 emits vrihi_sliced cue")

	# Verify immediate card textures loaded + clickable zoom emits photo_zoomed
	for i: int in gallery.get_card_count():
		var ar: float = gallery.get_card_texture_aspect_ratio(i)
		_check(ar > 0.4 and ar < 3.0, "Ch05 card %d texture loaded with valid AR %.2f" % [i, ar])
	var zoomed_labels: Array[String] = []
	gallery.photo_zoomed.connect(func(lbl: String) -> void: zoomed_labels.append(lbl))
	gallery.open_zoom(0, true)
	await process_frame
	_check(gallery.is_zoomed() and gallery.get_zoomed_label() == "Sidhma", "Ch05 card zoom opens Sidhma")
	_check("Sidhma" in zoomed_labels and "photo_zoomed" in cue_events, "Ch05 zoom emits photo_zoomed reactive cue")
	gallery.close_zoom(true)
	await process_frame
	_check(not gallery.is_zoomed(), "Ch05 card zoom closes cleanly")

	# --- Scene 06: Lohita (1/16, Layer 2, Forceps OFF, 4 disease cards) ---
	director.select_chapter(5)
	await process_frame
	var ch06: ChapterData = director.get_chapter(5)
	_check(skin.visible and skin.get_focus_layer() == 1, "Ch06 focuses Layer 2 (index 1)")
	_check(not skin.is_forceps_visible(), "Ch06 hides surgical forceps on Layer 2")
	_check(vrihi.visible and vrihi.get_divisions() == 16 and vrihi.get_grain_count() == 1, "Ch06 shows 1/16 VrihiDisplay")
	_check("द्वितीया लोहिता" in ch06.shloka_text, "Ch06 verbatim shloka preserved")
	var next_lbl_ch06: Label3D = controls._buttons["next"]["label"] as Label3D
	_check(next_lbl_ch06.text == "Next ›", "Ch06 restores standard Next button label (got '%s')" % next_lbl_ch06.text)
	_check(gallery.visible and gallery.get_card_count() == 4, "Ch06 gallery immediately visible with 4 cards")
	_check(gallery.get_card_label(0) == "Tilakalaka" and gallery.get_card_label(1) == "Tilakalaka" and gallery.get_card_label(2) == "Nyaccha" and gallery.get_card_label(3) == "Vyanga", "Ch06 verbatim disease captions")

	# Verify ghosting on Layer 1 (index 0) and opaque hero on Layer 2 (index 1)
	var l0_entry: Dictionary = skin._layer_surface_mats[0][0] as Dictionary
	var l1_entry: Dictionary = skin._layer_surface_mats[1][0] as Dictionary
	var l0_mi: MeshInstance3D = l0_entry["mesh"] as MeshInstance3D
	var l1_mi: MeshInstance3D = l1_entry["mesh"] as MeshInstance3D
	_check(l0_mi.get_surface_override_material(int(l0_entry["surface_idx"])) == l0_entry["ghost_mat"], "Ch06 ghosts Layer 1")
	_check(l1_mi.get_surface_override_material(int(l1_entry["surface_idx"])) == l1_entry["opaque_mat"], "Ch06 renders Layer 2 opaque")

	# --- Scene 07: Shweta (1/12, Layer 3, Forceps ON, 5 disease cards, verbatim typos) ---
	director.select_chapter(6)
	await process_frame
	var ch07: ChapterData = director.get_chapter(6)
	_check(skin.visible and skin.get_focus_layer() == 2, "Ch07 focuses Layer 3 (index 2)")
	_check(skin.is_forceps_visible() and skin.get_forceps_layer() == 2, "Ch07 shows surgical forceps on Layer 3")
	_check(vrihi.visible and vrihi.get_divisions() == 12 and vrihi.get_grain_count() == 1, "Ch07 shows 1/12 VrihiDisplay")
	_check("तृतीया श्वेता" in ch07.shloka_text, "Ch07 verbatim shloka preserved")
	_check("one-twelveth" in ch07.narration_text and "Mashak" in ch07.narration_text, "Ch07 verbatim narration typos preserved")
	_check("one-twelveth" in ch07.vrihi_note, "Ch07 verbatim vrihi_note typo preserved")
	_check(gallery.visible and gallery.get_card_count() == 5, "Ch07 gallery immediately visible with 5 cards")
	_check(gallery.get_card_label(0) == "Charmadala" and gallery.get_card_label(1) == "Charmadala" and gallery.get_card_label(2) == "Ajagallika" and gallery.get_card_label(3) == "Ajagallika" and gallery.get_card_label(4) == "Mashak", "Ch07 verbatim disease captions")

	# Verify explode control triggers reactive cue
	controls.set_exploded(false, true)
	await process_frame
	controls.set_exploded(true, true)
	await process_frame
	_check("explode_close" in cue_events, "Explode toggle off emits explode_close cue")
	_check("explode_open" in cue_events, "Explode toggle on emits explode_open cue")

	# --- Scene 08: Tamra (1/8, Layer 4, Copper glow, Forceps OFF, 2 disease cards, 'नामS') ---
	director.select_chapter(7)
	await create_timer(0.45).timeout
	await process_frame
	var ch08: ChapterData = director.get_chapter(7)
	_check(skin.visible and skin.get_focus_layer() == 3, "Ch08 focuses Layer 4 (index 3)")
	_check(not skin.is_forceps_visible(), "Ch08 hides surgical forceps on Layer 4")
	_check(vrihi.visible and vrihi.get_divisions() == 8 and vrihi.get_grain_count() == 1, "Ch08 shows 1/8 VrihiDisplay")
	_check("चतुर्थी ताम्रा नामS" in ch08.shloka_text, "Ch08 verbatim 'नामS' preserved")
	_check(gallery.visible and gallery.get_card_count() == 2, "Ch08 gallery immediately visible with 2 cards")
	_check(gallery.get_card_label(0) == "Kilasa Kushtha" and gallery.get_card_label(1) == "Kilasa Kushtha", "Ch08 Kilasa Kushtha captions")

	# Verify copper rim color on Tamra opaque material
	var l3_entry: Dictionary = skin._layer_surface_mats[3][0] as Dictionary
	var l3_mat: ShaderMaterial = l3_entry["opaque_mat"] as ShaderMaterial
	var rim_col: Color = l3_mat.get_shader_parameter("rim_color") as Color
	_check(rim_col.r > 0.85 and rim_col.g > 0.40 and rim_col.b < 0.35, "Ch08 applies copper glow rim color (got %s)" % str(rim_col))

	# Verify all 15 disease card textures across Ch 05..08 exist cleanly
	for idx: int in [4, 5, 6, 7]:
		var ch: ChapterData = director.get_chapter(idx)
		for p: String in ch.disease_texture_paths:
			_check(ResourceLoader.exists(p), "Texture exists: %s" % p)

	# Verify returning to Hub clears all layer_focus UI and marks Ch05..08 visited
	director.go_hub()
	await process_frame
	_check(not gallery.visible and not vrihi.visible and not skin.visible and not scroll.visible, "Hub clears layer_focus components")
	for idx: int in [4, 5, 6, 7]:
		_check(labels.is_index_visited(idx), "Visited dot set for chapter index %d" % idx)

	audio.stop_all()
	main.free()
	print("TASK-9 SCENES 05-08 TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
