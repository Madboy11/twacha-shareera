extends SceneTree
## Comprehensive headless E2E test suite for Twacha-Shareera (Scenes 01-12).
## Run: /home/mbg/.local/bin/godot --headless --path . --script res://tests/test_twacha_all_scenes.gd

const UI_LAYER_BIT: int = 16
const TEST_PROGRESS_PATH: String = "user://test_twacha_e2e_progress.cfg"
const EXPECTED_DISEASE_COUNTS: Array[int] = [4, 4, 5, 2, 5, 6, 4]
const EXPECTED_FONTS: Array[String] = [
	"res://assests/fonts/NotoSerifDevanagari-Regular.ttf",
	"res://assests/fonts/NotoSerifDevanagari-Bold.ttf",
	"res://assests/fonts/NotoSansDevanagariUI-Regular.ttf",
	"res://assests/fonts/NotoSansDevanagariUI-Bold.ttf",
	"res://assests/fonts/NotoSerif-Regular.ttf",
	"res://assests/fonts/NotoSerif-Bold.ttf",
	"res://assests/fonts/NotoSans-Regular.ttf",
	"res://assests/fonts/NotoSans-Bold.ttf",
]
const SCENE03_SCROLL_REF: String = "res://assests/textures/pdf_refs/scene03_sanskrit_scroll.png"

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
	var tests: Array[String] = [
		"_test_chapters_verbatim_and_textures",
		"_test_fonts_and_audio_assets",
		"_test_progress_store_roundtrip_and_recovery",
		"_test_all_12_scenes_live_e2e",
	]
	for t: String in tests:
		var ok: Variant = await call(t)
		if ok != true:
			_failed += 1
			push_error("FAIL %s: did not finish cleanly" % t)
	await process_frame
	print("TWACHA E2E ALL-SCENES SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_chapters_verbatim_and_textures() -> bool:
	var chapters: Array[ChapterData] = SceneCatalog.get_all_chapters()
	_check(chapters.size() == 12, "SceneCatalog loads 12 ChapterData .tres resources (got %d)" % chapters.size())
	if chapters.size() != 12:
		return true

	_check(ResourceLoader.exists(SCENE03_SCROLL_REF), "Scene 03 scroll reference PNG exists")
	var scroll_tex: Resource = load(SCENE03_SCROLL_REF)
	_check(scroll_tex is Texture2D, "Scene 03 scroll reference PNG loads as Texture2D")

	var total_diseases: int = 0
	for i: int in 12:
		var ch: ChapterData = chapters[i]
		_check(ch != null, "Chapter %d resource non-null" % (i + 1))
		_check(ch.number == i + 1, "Chapter %d number matches index" % (i + 1))
		_check(not ch.title.is_empty(), "Chapter %02d has non-empty title" % ch.number)
		_check(ch.disease_labels.size() == ch.disease_texture_paths.size(), "Ch%02d disease labels/paths paired 1-to-1" % ch.number)

		if i >= 4 and i <= 10:
			var expected_cnt: int = EXPECTED_DISEASE_COUNTS[i - 4]
			_check(ch.disease_texture_paths.size() == expected_cnt, "Ch%02d has %d disease images (got %d)" % [ch.number, expected_cnt, ch.disease_texture_paths.size()])
		total_diseases += ch.disease_texture_paths.size()

		for p: String in ch.disease_texture_paths:
			_check(not ("img-047" in p), "Stock graphic img-047 excluded from Ch%02d" % ch.number)
			_check(ResourceLoader.exists(p), "Disease texture exists: %s" % p)
			var tex: Resource = load(p)
			_check(tex is Texture2D, "Disease texture loads as Texture2D: %s" % p)

	_check(total_diseases == 30, "Total disease photos across all chapters == 30 (got %d)" % total_diseases)

	# Verbatim PDF invariants (must not be silently rewritten)
	_check("one-twelveth" in chapters[6].narration_text or "one-twelveth" in chapters[6].vrihi_note or "one-twelveth" in chapters[6].summary, "Ch07 preserves verbatim 'one-twelveth'")
	_check("Mashak" in str(chapters[6].disease_labels), "Ch07 preserves verbatim 'Mashak'")
	_check("चतुर्थी ताम्रा नामS" in chapters[7].shloka_text, "Ch08 preserves verbatim 'चतुर्थी ताम्रा नामS'")
	_check("Divides into 5 equal parts" in chapters[9].animation_note and "One part glow" in chapters[9].animation_note, "Ch10 preserves verbatim animation_note")
	_check("equal to one Vrihi" in chapters[9].narration_text, "Ch10 preserves verbatim 'equal to one Vrihi'")
	_check("Arbuda -Neoplasm" in chapters[9].disease_labels, "Ch10 preserves verbatim 'Arbuda -Neoplasm'")
	_check("Shlipada – Filariasis" in chapters[9].disease_labels, "Ch10 preserves verbatim 'Shlipada – Filariasis'")
	_check("Galaganda – Goitre" in chapters[9].disease_labels, "Ch10 preserves verbatim 'Galaganda – Goitre'")
	_check("Vidhradi" in chapters[10].disease_labels, "Ch11 preserves verbatim 'Vidhradi'")
	_check(chapters[11].station_type == "summary", "Ch12 station_type is 'summary'")
	return true


func _test_fonts_and_audio_assets() -> bool:
	for fp: String in EXPECTED_FONTS:
		_check(ResourceLoader.exists(fp), "Font file exists: %s" % fp)
		var f: Resource = load(fp)
		_check(f is FontFile, "Font loads as FontFile: %s" % fp)

	var layout_path: String = str(ProjectSettings.get_setting("audio/buses/default_bus_layout", ""))
	var resolved_layout_path: String = ResourceUID.uid_to_path(layout_path) if layout_path.begins_with("uid://") else layout_path
	_check(resolved_layout_path == "res://default_bus_layout.tres", "Audio bus layout configured in project.godot (got '%s' -> '%s')" % [layout_path, resolved_layout_path])
	for bus_name: String in ["Master", "Ambience", "SFX", "Voice"]:
		_check(AudioServer.get_bus_index(bus_name) >= 0, "Audio bus exists: %s" % bus_name)

	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0 and AudioServer.get_bus_effect_count(amb_idx) >= 1:
		var fx: AudioEffect = AudioServer.get_bus_effect(amb_idx, 0)
		_check(fx is AudioEffectCompressor and (fx as AudioEffectCompressor).sidechain == &"Voice", "Ambience ducks against Voice")

	var manifest_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/audio_manifest.json"))
	_check(manifest_raw is Dictionary, "data/audio_manifest.json parses cleanly")
	if not (manifest_raw is Dictionary):
		return true
	var manifest: Dictionary = manifest_raw as Dictionary

	var shlokas: Array = manifest.get("shlokas", []) as Array
	var narrations: Array = manifest.get("narration", []) as Array
	var cues: Array = manifest.get("cues", []) as Array
	var sfx: Array = manifest.get("sfx", []) as Array
	var ambience: Array = manifest.get("ambience", []) as Array

	_check(shlokas.size() == 9, "9 shloka OGG entries in manifest")
	_check(narrations.size() == 12, "12 narration OGG entries in manifest")
	_check(cues.size() == 8, "8 reactive cue OGG entries in manifest")
	_check(sfx.size() == 3, "3 SFX OGG entries in manifest")
	_check(ambience.size() == 1, "1 ambience OGG entry in manifest")

	for group_name: String in ["shlokas", "narration", "cues", "sfx", "ambience"]:
		for raw: Variant in (manifest.get(group_name, []) as Array):
			var entry: Dictionary = raw as Dictionary
			var res_path: String = str(entry.get("res_path", ""))
			var stream: AudioStream = AudioDirector.load_audio_stream(res_path)
			_check(stream != null and stream.get_length() > 0.03, "%s loads with length > 0.03s: %s" % [group_name, res_path])

	var chapters: Array[ChapterData] = SceneCatalog.get_all_chapters()
	for ch: ChapterData in chapters:
		_check(AudioDirector.load_audio_stream(ch.narration_audio_path) != null, "Ch%02d narration OGG loads" % ch.number)
		if ch.has_shloka():
			_check(AudioDirector.load_audio_stream(ch.shloka_audio_path) != null, "Ch%02d shloka OGG loads" % ch.number)
	return true


func _test_progress_store_roundtrip_and_recovery() -> bool:
	var store := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	store.reset(true)

	# Missing file recovery
	_check(not store.load_store(), "Missing ProgressStore returns false")
	_check(store.get_visited_count() == 0 and store.last_chapter_index == 0 and not store.muted, "Missing store resets cleanly")

	# First save (v1) + second save (rotates v1 into .bak)
	store.mark_visited("01_welcome")
	store.mark_visited("03_seven_layers")
	store.set_last_chapter_index(2)
	store.set_muted(false)
	_check(store.save() == OK, "ProgressStore save #1 OK")

	store.mark_visited("09_vedini")
	store.set_last_chapter_index(8)
	store.set_muted(true)
	_check(store.save() == OK, "ProgressStore save #2 OK (rotates .bak)")

	var reader := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	_check(reader.load_store(), "ProgressStore round-trip load OK")
	_check(reader.get_visited_count() == 3 and reader.is_visited("09_vedini"), "Round-trip visited preserved")
	_check(reader.last_chapter_index == 8 and reader.muted, "Round-trip index & mute preserved")

	# Corrupt primary file -> recovers from .bak
	var f_corrupt: FileAccess = FileAccess.open(TEST_PROGRESS_PATH, FileAccess.WRITE)
	_check(f_corrupt != null, "Open primary progress file to inject corruption")
	if f_corrupt != null:
		f_corrupt.store_string("<<<CORRUPT GARBAGE>>>\n[[bad")
		f_corrupt.close()

	var bak_reader := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	_check(bak_reader.load_store(), "Corrupt primary recovers from .bak")
	_check(bak_reader.last_chapter_index == 2 and bak_reader.is_visited("03_seven_layers"), "Recovered .bak matches prior valid snapshot")

	# Newer schema version rejected cleanly
	var abs_bak: String = ProjectSettings.globalize_path(TEST_PROGRESS_PATH + ".bak")
	if FileAccess.file_exists(TEST_PROGRESS_PATH + ".bak"):
		DirAccess.remove_absolute(abs_bak)
	var f_future: FileAccess = FileAccess.open(TEST_PROGRESS_PATH, FileAccess.WRITE)
	if f_future != null:
		f_future.store_string("[meta]\nversion=99\n[progress]\nvisited_chapters=[]\nlast_chapter_index=5\nmuted=true\n")
		f_future.close()

	var future_reader := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	_check(not future_reader.load_store(), "Future-version ProgressStore rejected safely")
	_check(future_reader.get_visited_count() == 0 and future_reader.last_chapter_index == 0 and not future_reader.muted, "Future-version resets to defaults")

	# Corrupt primary without .bak -> clean defaults
	var f_bad: FileAccess = FileAccess.open(TEST_PROGRESS_PATH, FileAccess.WRITE)
	if f_bad != null:
		f_bad.store_string("")
		f_bad.close()
	var empty_reader := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	_check(not empty_reader.load_store(), "Empty primary without .bak returns false")
	_check(empty_reader.get_visited_count() == 0, "Empty primary yields 0 visited")

	store.reset(true)
	return true


func _collect_lights(node: Node, out: Array[Light3D]) -> void:
	if node is Light3D:
		out.append(node as Light3D)
	for child: Node in node.get_children():
		_collect_lights(child, out)


func _collect_areas(node: Node, out: Array[Area3D]) -> void:
	if node is Area3D:
		out.append(node as Area3D)
	for child: Node in node.get_children():
		_collect_areas(child, out)


func _test_all_12_scenes_live_e2e() -> bool:
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load res://scenes/main.tscn")
	if packed == null:
		return true

	var main := packed.instantiate() as MainScene
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = TEST_PROGRESS_PATH
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var main_id: int = main.get_instance_id()
	var lab: LabEnvironment = main.lab_environment
	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var body: FloatingBody = main.floating_body
	var labels: BodyLabels = main.body_labels
	var skin: SkinLayerBlock = main.skin_layer_block
	var vrihi: VrihiDisplay = main.vrihi_display
	var kshira: KshiraSantanaProp = main.kshira_santana
	var scroll: ShlokaScrollPanel = main.shloka_panel
	var gallery: DiseaseGalleryPanel = main.disease_gallery
	var table: SummaryTablePanel = main.summary_table
	var board: StationTextBoard = main.station_board
	var controls: ChapterControls = main.chapter_controls
	var rig: VRRig = main.vr_rig

	# --- Quest 3 dynamic light budget (<= 7 lights) ---
	var lights: Array[Light3D] = []
	_collect_lights(main, lights)
	_check(lights.size() <= 7, "Active dynamic Light3D count <= 7 (got %d)" % lights.size())

	# --- Layer 5 ("ui" bit 16) hitboxes across interactive components ---
	_check(labels.get_hit_areas().size() == 12, "BodyLabels exposes 12 Area3D hitboxes")
	var skin_areas: Array[Area3D] = []
	_collect_areas(skin, skin_areas)
	_check(skin_areas.size() == 14, "SkinLayerBlock has 14 Area3D hitboxes (got %d)" % skin_areas.size())
	for sa: Area3D in skin_areas:
		_check(sa.collision_layer == UI_LAYER_BIT, "SkinLayerBlock hitbox %s on layer 5" % sa.name)
	var ctrl_areas: Array[Area3D] = controls.get_hit_areas()
	_check(ctrl_areas.size() >= 8, "ChapterControls exposes >= 8 UI hitboxes (got %d)" % ctrl_areas.size())
	for ca: Area3D in ctrl_areas:
		_check(ca.collision_layer == UI_LAYER_BIT, "ChapterControls hitbox %s on layer 5" % ca.name)
	var tbl_areas: Array[Area3D] = table.get_row_hit_areas()
	_check(tbl_areas.size() == 7, "SummaryTablePanel exposes 7 row hitboxes")
	for ta: Area3D in tbl_areas:
		_check(ta.collision_layer == UI_LAYER_BIT, "SummaryTablePanel hitbox %s on layer 5" % ta.name)

	# --- Walk Ch 01 -> 12 -> 01 in persistent MainScene ---
	var expected_vrihi_div: Dictionary = {3: 18, 4: 18, 5: 16, 6: 12, 7: 8, 8: 5, 9: 1, 10: 1}
	var expected_vrihi_grains: Dictionary = {3: 1, 4: 1, 5: 1, 6: 1, 7: 1, 8: 1, 9: 1, 10: 2}
	var expected_forceps: Dictionary = {4: 0, 6: 2, 9: 5}

	for idx: int in 12:
		director.select_chapter(idx)
		await process_frame
		_check(main.get_instance_id() == main_id, "Ch%02d stays in persistent MainScene" % (idx + 1))
		_check(director.get_current_index() == idx, "Ch%02d active index == %d" % [idx + 1, idx])

		if idx == 0:
			_check(body.visible and labels.visible, "Ch01 shows FloatingBody + BodyLabels")
			_check(not controls.visible and not skin.visible and not table.visible, "Ch01 hides study station UI")
		elif idx == 1:
			_check(body.visible and kshira.visible and kshira.get_layer_count() == 3, "Ch02 shows FloatingBody + 3-layer Kshira-Santana")
			_check(scroll.visible and not scroll.is_scroll_mode and controls.visible, "Ch02 shows compact shloka + controls")
		elif idx == 2:
			_check(skin.visible and scroll.visible and scroll.is_scroll_mode and board.visible, "Ch03 shows SkinLayerBlock + scroll + numbered strip")
		elif idx == 3:
			_check(vrihi.visible and vrihi.get_divisions() == 18 and board.visible, "Ch04 shows 1/18 Vrihi + flow card")
		elif idx >= 4 and idx <= 10:
			var expected_layer: int = idx - 4
			_check(skin.visible and skin.get_focus_layer() == expected_layer, "Ch%02d focuses SkinLayerBlock layer %d" % [idx + 1, expected_layer])
			_check(vrihi.visible and vrihi.get_divisions() == int(expected_vrihi_div[idx]) and vrihi.get_grain_count() == int(expected_vrihi_grains[idx]), "Ch%02d Vrihi config (%d div, %d grain)" % [idx + 1, int(expected_vrihi_div[idx]), int(expected_vrihi_grains[idx])])
			_check(gallery.visible and gallery.get_card_count() == EXPECTED_DISEASE_COUNTS[idx - 4], "Ch%02d immediate gallery shows %d cards" % [idx + 1, EXPECTED_DISEASE_COUNTS[idx - 4]])
			_check(not gallery.is_zoomed(), "Ch%02d gallery starts unblurred/unzoomed" % (idx + 1))
			for g_area: Area3D in gallery.get_card_hit_areas():
				_check(g_area.collision_layer == UI_LAYER_BIT, "Ch%02d gallery card hitbox on layer 5" % (idx + 1))
			if expected_forceps.has(idx):
				_check(skin.is_forceps_visible() and skin.get_forceps_layer() == int(expected_forceps[idx]), "Ch%02d shows forceps on layer %d" % [idx + 1, int(expected_forceps[idx])])
			else:
				_check(not skin.is_forceps_visible(), "Ch%02d hides forceps" % (idx + 1))
			if idx == 4:
				var next_lbl: Label3D = controls.find_child("NextLabel", true, false) as Label3D
				_check(next_lbl == null or "Next Laye" in next_lbl.text, "Ch05 Next button keeps verbatim label if exposed")
		elif idx == 11:
			_check(table.visible and table.get_row_count() == 7 and skin.visible and is_equal_approx(skin.get_explode(), 0.0), "Ch12 shows assembled block + 7-row SummaryTablePanel")

	# Back to Hub (Ch 01)
	director.select_chapter(0)
	await process_frame
	_check(body.visible and labels.visible and not table.visible and not skin.visible and not gallery.visible, "Ch12 -> Ch01 restores Hub cleanly")
	for visited_idx: int in 12:
		_check(labels.is_index_visited(visited_idx), "Visited dot recorded for Ch%02d" % (visited_idx + 1))

	# --- SkinLayerBlock explode / focus / peel / summary / interaction events ---
	var skin_events: Array[String] = []
	var summary_steps: Array[int] = []
	skin.interaction_event.connect(func(ev_id: String, _p: Dictionary) -> void: skin_events.append(ev_id))
	skin.summary_layer_lit.connect(func(s_idx: int) -> void: summary_steps.append(s_idx))

	skin.set_explode(0.0, false)
	skin.set_explode(0.9, false)
	skin.set_explode(0.0, false)
	skin.set_focus_layer(4)
	skin.rotate_inspect(0.25)
	for peel_idx: int in [0, 2, 5]:
		skin.play_peel_animation(peel_idx, true)
		_check(skin.is_forceps_visible() and skin.get_forceps_layer() == peel_idx, "Forceps peel active on layer %d" % peel_idx)
	skin.set_forceps_for_layer(1, true)
	_check(not skin.is_forceps_visible(), "Forceps disabled on non-peel layer 1")
	skin.jump_summary_step(2)
	skin.stop_summary_sequence()
	_check("explode_open" in skin_events, "SkinLayerBlock emits explode_open")
	_check("explode_close" in skin_events, "SkinLayerBlock emits explode_close")
	_check("layer_isolated" in skin_events, "SkinLayerBlock emits layer_isolated")
	_check("rotate_inspect" in skin_events, "SkinLayerBlock emits rotate_inspect")
	_check("summary_step" in skin_events and 2 in summary_steps, "SkinLayerBlock emits summary_step + summary_layer_lit")

	# --- VrihiDisplay modes (18, 16, 12, 8, 5, 1, 2) ---
	var vrihi_modes: Array[Array] = [
		[18, 1, 1],
		[16, 1, 1],
		[12, 1, 1],
		[8, 1, 1],
		[5, 1, 1],
		[1, 0, 1],
		[1, 0, 2],
	]
	for mode: Array in vrihi_modes:
		var divs: int = int(mode[0])
		var glow_c: int = int(mode[1])
		var grains: int = int(mode[2])
		vrihi.set_division_config(divs, glow_c, grains, "test")
		vrihi.snap_reveal_complete()
		_check(vrihi.get_divisions() == divs and vrihi.get_grain_count() == grains, "VrihiDisplay mode div=%d grains=%d valid" % [divs, grains])
		_check(vrihi.is_secondary_visible() == (grains == 2), "VrihiDisplay secondary grain visibility matches count=%d" % grains)
		_check((vrihi.get_glow_index() == 0) == (glow_c > 0), "VrihiDisplay glow state matches glow_count=%d" % glow_c)

	# --- AudioDirector cooldown & mute ---
	audio.reset_cooldowns()
	audio.stop_all()
	audio.cue_cooldown_sec = 4.0
	audio.global_cue_gap_sec = 0.0
	var first_cue: bool = audio.play_reactive_cue("layer_exploded", "Exploded.", false, true)
	var second_cue: bool = audio.play_reactive_cue("layer_exploded", "Exploded.", false, false)
	_check(first_cue, "AudioDirector accepts initial reactive cue")
	_check(not second_cue, "AudioDirector suppresses duplicate cue inside cooldown")
	audio.set_muted(true)
	_check(audio.is_muted() and AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "AudioDirector mute mutes Master bus")
	audio.set_muted(false)
	_check(not audio.is_muted() and not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "AudioDirector unmute restores Master bus")
	audio.stop_all()

	# --- v0.4.0 Lab room & furniture obstacle collision bounds ---
	var room: Rect2 = lab.get_room_bounds()
	_check(is_equal_approx(room.size.x, 10.0) and is_equal_approx(room.size.y, 9.6), "v0.4.0 room bounds intact (10.0x9.6)")
	_check(rig.room_bounds == room, "VRRig room_bounds synced with LabEnvironment")
	_check(rig.obstacle_rects.size() >= 6, "v0.4.0 furniture obstacle rects intact (%d)" % rig.obstacle_rects.size())
	_check(is_equal_approx(rig.min_body_distance, 0.78), "v0.4.0 body keepout radius intact (0.78 m)")

	var saved_rig_pos: Vector3 = rig.global_position
	var head_offset: Vector3 = rig.xr_camera.position

	# Outside wall clamp (+X, +Z)
	rig.global_position = Vector3(8.5, 0.0, 7.5) - head_offset
	var hit_wall: bool = rig._enforce_head_bounds()
	var head_wall: Vector3 = rig.get_head_position()
	_check(hit_wall and head_wall.x <= room.end.x - rig.head_collision_radius + 0.005, "Wall clamp keeps head inside +X wall (x=%.3f)" % head_wall.x)
	_check(head_wall.z <= room.end.y - rig.head_collision_radius + 0.005, "Wall clamp keeps head inside +Z wall (z=%.3f)" % head_wall.z)

	# Inside obstacle bench push-out
	var obs0: Rect2 = rig.obstacle_rects[0]
	var obs_center: Vector2 = obs0.get_center()
	rig.global_position = Vector3(obs_center.x, 0.0, obs_center.y) - head_offset
	var hit_obs: bool = rig._enforce_head_bounds()
	var head_obs: Vector3 = rig.get_head_position()
	_check(hit_obs and not obs0.has_point(Vector2(head_obs.x, head_obs.z)), "Obstacle collision pushes head outside furniture rect %s" % str(obs0))

	# Inside central floating-body keepout circle
	rig.global_position = Vector3(rig.zone_center.x + 0.1, 0.0, rig.zone_center.y + 0.1) - head_offset
	var hit_body: bool = rig._enforce_head_bounds()
	var head_body: Vector3 = rig.get_head_position()
	var body_dist: float = Vector2(head_body.x, head_body.z).distance_to(rig.zone_center)
	_check(hit_body and body_dist >= rig.min_body_distance - 0.005, "Body keepout keeps head >= 0.78m (got %.3f)" % body_dist)

	rig.global_position = saved_rig_pos

	audio.set_ambience_enabled(false)
	audio.stop_all()
	main.queue_free()
	await process_frame
	await process_frame
	var cleanup_store := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	cleanup_store.reset(true)
	return true
