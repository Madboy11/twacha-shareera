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
		print("FAIL: " + msg)


func _run_all() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load scenes/main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = "user://test_task10_progress.cfg"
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
	var board: StationTextBoard = main.station_board
	var table: SummaryTablePanel = main.summary_table
	var controls: ChapterControls = main.chapter_controls

	var cue_events: Array[String] = []
	director.explanation_requested.connect(func(ev_id: String, _txt: String) -> void: cue_events.append(ev_id))

	# --- Scene 09: Vedini (1/5, Layer 5, Nerve Pulse, Forceps OFF, 5 disease cards) ---
	director.select_chapter(8)
	await create_timer(0.45).timeout
	await process_frame
	var ch09: ChapterData = director.get_chapter(8)
	_check(main.get_instance_id() == main_id, "Ch09 zero scene reload")
	_check(not body.visible and not labels.visible and not table.visible, "Ch09 hides hub & summary table")
	_check(skin.visible and skin.get_focus_layer() == 4, "Ch09 focuses Layer 5 Vedini (index 4)")
	_check(not skin.is_forceps_visible(), "Ch09 hides surgical forceps on Layer 5")
	_check(vrihi.visible and vrihi.get_divisions() == 5 and vrihi.get_grain_count() == 1, "Ch09 shows 1/5 VrihiDisplay")
	_check(not board.visible, "Ch09 hides StationTextBoard")
	_check(scroll.visible and not scroll.is_scroll_mode, "Ch09 shows compact shloka card")
	_check("पञ्चमी वेदिनी नाम" in ch09.shloka_text, "Ch09 verbatim shloka preserved")
	var nerves_mi: MeshInstance3D = skin.find_child("Detail_Nerves", true, false) as MeshInstance3D
	var vedini_mi: MeshInstance3D = skin.find_child("Layer_05_Vedini", true, false) as MeshInstance3D
	_check(nerves_mi != null and vedini_mi != null, "Ch09 Detail_Nerves & Layer_05_Vedini exist")
	if nerves_mi != null and vedini_mi != null:
		var nm: ShaderMaterial = nerves_mi.get_surface_override_material(0) as ShaderMaterial
		var vm: ShaderMaterial = vedini_mi.get_surface_override_material(0) as ShaderMaterial
		_check(nm != null and float(nm.get_shader_parameter("pulse_strength")) > 1.0, "Ch09 nerve mesh pulses brightly")
		_check(vm != null and float(vm.get_shader_parameter("pulse_strength")) > 0.3, "Ch09 Vedini slab pulses")
	_check(gallery.visible and gallery.get_card_count() == 5, "Ch09 gallery immediately visible with 5 cards (4 Kushtha + Visarpa)")
	_check(gallery.get_card_label(0) == "Kushtha" and gallery.get_card_label(4) == "Visarpa", "Ch09 Kushtha & Visarpa captions")
	_check(audio.get_active_channel() == "shloka", "Ch09 plays shloka channel (got '%s')" % audio.get_active_channel())

	# --- Scene 10: Rohini (1 Vrihi, Layer 6, Forceps ON, verbatim anim note, 6 disease cards) ---
	director.select_chapter(9)
	await process_frame
	var ch10: ChapterData = director.get_chapter(9)
	_check(skin.visible and skin.get_focus_layer() == 5, "Ch10 focuses Layer 6 Rohini (index 5)")
	_check(skin.is_forceps_visible() and skin.get_forceps_layer() == 5, "Ch10 shows surgical forceps lift on Layer 6")
	_check(vrihi.visible and vrihi.get_divisions() == 1 and vrihi.get_grain_count() == 1, "Ch10 shows 1 Vrihi whole grain")
	_check("षष्ठी रोहिणी नाम" in ch10.shloka_text, "Ch10 verbatim shloka preserved")
	_check("equal to one Vrihi" in ch10.narration_text and "equal to one Vrihi" in ch10.vrihi_note, "Ch10 verbatim 'equal to one Vrihi' preserved")
	_check("Divides into 5 equal parts" in ch10.animation_note and "One part glow" in ch10.animation_note, "Ch10 verbatim animation_note preserved")
	_check(board.visible, "Ch10 displays verbatim animation note card on StationTextBoard")
	var note_l1: Label3D = board.find_child("NoteLine_1", true, false) as Label3D
	var note_l2: Label3D = board.find_child("NoteLine_2", true, false) as Label3D
	_check(note_l1 != null and note_l1.text == "Divides into 5 equal parts", "Ch10 NoteLine_1 verbatim")
	_check(note_l2 != null and note_l2.text == "One part glow", "Ch10 NoteLine_2 verbatim")
	_check(gallery.visible and gallery.get_card_count() == 6, "Ch10 gallery immediately visible with 6 cards")
	_check(gallery.get_card_label(0) == "Granthi" and gallery.get_card_label(1) == "Granthi", "Ch10 Granthi captions")
	_check(gallery.get_card_label(2) == "Apachi", "Ch10 Apachi caption")
	_check(gallery.get_card_label(3) == "Arbuda -Neoplasm", "Ch10 verbatim 'Arbuda -Neoplasm' caption")
	_check(gallery.get_card_label(4) == "Shlipada – Filariasis", "Ch10 verbatim 'Shlipada – Filariasis' caption")
	_check(gallery.get_card_label(5) == "Galaganda – Goitre", "Ch10 verbatim 'Galaganda – Goitre' caption")

	# --- Scene 11: Mamsadhara (2 Vrihi stacked, Layer 7, Forceps OFF, 4 disease cards, Vidhradi) ---
	director.select_chapter(10)
	await process_frame
	var ch11: ChapterData = director.get_chapter(10)
	_check(skin.visible and skin.get_focus_layer() == 6, "Ch11 focuses Layer 7 Mamsadhara (index 6)")
	_check(not skin.is_forceps_visible(), "Ch11 hides surgical forceps on Layer 7")
	_check(vrihi.visible and vrihi.get_grain_count() == 2 and vrihi.is_secondary_visible(), "Ch11 shows 2 stacked glowing Vrihi grains")
	_check(not board.visible, "Ch11 clears StationTextBoard")
	_check("सप्तमी मांसधरा नाम" in ch11.shloka_text, "Ch11 verbatim shloka preserved")
	_check(gallery.visible and gallery.get_card_count() == 4, "Ch11 gallery immediately visible with 4 cards")
	_check(gallery.get_card_label(0) == "Bhagandara" and gallery.get_card_label(1) == "Bhagandara", "Ch11 Bhagandara captions")
	_check(gallery.get_card_label(2) == "Vidhradi", "Ch11 verbatim 'Vidhradi' caption")
	_check(gallery.get_card_label(3) == "Arsha", "Ch11 Arsha caption")
	var muscle_mi: MeshInstance3D = skin.find_child("Detail_MuscleBase", true, false) as MeshInstance3D
	_check(muscle_mi != null, "Ch11 Detail_MuscleBase exists")
	if muscle_mi != null:
		var mm: ShaderMaterial = muscle_mi.get_surface_override_material(0) as ShaderMaterial
		_check(mm != null and mm.shader.resource_path.ends_with("skin_layer_opaque.gdshader"), "Ch11 muscle fascia renders opaque with Layer 7")

	# --- Scene 12: Summary (Assembled 7 layers + sequential light-up loop + SummaryTablePanel + jump) ---
	director.select_chapter(11)
	await process_frame
	await process_frame
	var ch12: ChapterData = director.get_chapter(11)
	_check(ch12.station_type == "summary", "Ch12 station_type == 'summary'")
	_check(not body.visible and not labels.visible and not gallery.visible and not vrihi.visible and not scroll.visible and not board.visible, "Ch12 hides non-summary widgets")
	_check(skin.visible and skin.get_focus_layer() == -1 and is_equal_approx(skin.get_explode(), 0.0), "Ch12 shows assembled 7-layer block")
	_check(table.visible and table.get_row_count() == 7, "Ch12 SummaryTablePanel visible with 7 rows")
	_check(controls.visible, "Ch12 ChapterControls visible")
	_check(audio.get_active_channel() == "narration", "Ch12 plays final narration (got '%s')" % audio.get_active_channel())

	# Verify exact 7 PDF rows in SummaryTablePanel
	var expected_rows: Array[Array] = [
		["Avabhasini", "1/18", "Sidhma, Padmakantaka"],
		["Lohita", "1/16", "Tilakalaka, Nyaccha, Vyanga"],
		["Shweta", "1/12", "Charmadala, Ajagallika, Mashaka"],
		["Tamra", "1/8", "Kilasa, Kushtha"],
		["Vedini", "1/5", "Kushtha, Visarpa"],
		["Rohini", "1 Vrihi", "Granthi, Apachi, Arbuda, Shlipada, Galaganda"],
		["Mamsadhara", "2 Vrihi", "Bhagandara, Vidradhi, Arsha"],
	]
	for r_i: int in 7:
		var rdata: Dictionary = table.get_row_data(r_i)
		_check(str(rdata.get("layer", "")) == expected_rows[r_i][0], "Summary row %d layer == %s" % [r_i, expected_rows[r_i][0]])
		_check(str(rdata.get("thickness", "")) == expected_rows[r_i][1], "Summary row %d thickness == %s" % [r_i, expected_rows[r_i][1]])
		_check(str(rdata.get("diseases", "")) == expected_rows[r_i][2], "Summary row %d diseases verbatim" % r_i)

	# Verify all 7 SummaryTablePanel hit areas are on physics layer 5 ("ui" bit 16)
	var hit_areas: Array[Area3D] = table.get_row_hit_areas()
	_check(hit_areas.size() == 7, "SummaryTablePanel has 7 Area3D row hitboxes")
	for ha: Area3D in hit_areas:
		_check(ha.collision_layer == 16 and ha.monitorable, "Summary row hitbox %s on layer 16" % ha.name)

	# Verify summary_layer_lit syncs active row with SkinLayerBlock step
	skin.jump_summary_step(3)
	await process_frame
	_check(skin.get_summary_active_layer() == 3 and table.get_active_layer() == 3, "SummaryTablePanel syncs active row with SkinLayerBlock.summary_layer_lit(3)")
	skin.jump_summary_step(6)
	await process_frame
	_check(skin.get_summary_active_layer() == 6 and table.get_active_layer() == 6, "SummaryTablePanel syncs active row with SkinLayerBlock.summary_layer_lit(6)")

	# Verify interactive click-any-layer jump from SummaryTablePanel row
	table.handle_ray_collider(hit_areas[2], true) # Shweta -> Scene 07 (index 6)
	await process_frame
	_check(director.get_current_index() == 6 and skin.get_focus_layer() == 2, "Clicking Summary row 3 (Shweta) jumps to Scene 07")

	# Verify interactive click-any-layer jump from 3D SkinLayerBlock during Scene 12
	director.select_chapter(11)
	await process_frame
	skin.pick_layer(4) # Vedini -> Scene 09 (index 8)
	await process_frame
	_check(director.get_current_index() == 8 and skin.get_focus_layer() == 4, "Clicking 3D layer 5 (Vedini) in Summary jumps to Scene 09")

	# Verify returning to Hub clears summary_table and marks Ch09..12 visited
	director.select_chapter(11)
	await process_frame
	director.go_hub()
	await process_frame
	_check(not table.visible and not skin.visible and not gallery.visible and not vrihi.visible and not board.visible, "Hub clears Scene 12 components")
	for idx: int in [8, 9, 10, 11]:
		_check(labels.is_index_visited(idx), "Visited dot set for chapter index %d" % idx)

	# Verify all 15 disease texture paths across Ch 09..11 exist
	for idx: int in [8, 9, 10]:
		var ch: ChapterData = director.get_chapter(idx)
		for p: String in ch.disease_texture_paths:
			_check(ResourceLoader.exists(p), "Texture exists: %s" % p)

	# Verify p.24 stock graphic is NOT in any chapter resource
	for idx: int in director.get_chapter_count():
		var ch: ChapterData = director.get_chapter(idx)
		for p: String in ch.disease_texture_paths:
			_check(not ("img-047" in p), "Stock graphic excluded from %s" % ch.id)

	audio.stop_all()
	main.free()
	print("TASK-10 SCENES 09-12 TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
