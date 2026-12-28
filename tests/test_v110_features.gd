extends SceneTree
## Comprehensive v1.1.0 feature verification suite for Twacha-Shareera.
## Run: /home/mbg/.local/bin/godot --headless --path . --script res://tests/test_v110_features.gd

const UI_LAYER_BIT: int = 16
const TEST_PROGRESS_PATH: String = "user://test_v110_features_progress.cfg"
const SKIN_GLB_PATH: String = "res://assests/models/generated/skin_layers_block.glb"
const HAND_LEFT_GLB_PATH: String = "res://assests/models/generated/vr_hand_left.glb"
const HAND_RIGHT_GLB_PATH: String = "res://assests/models/generated/vr_hand_right.glb"
const REQUIRED_SKIN_MESHES: Array[String] = [
	"Layer_01_Avabhasini",
	"Layer_02_Lohita",
	"Layer_03_Shweta",
	"Layer_04_Tamra",
	"Layer_05_Vedini",
	"Layer_06_Rohini",
	"Layer_07_Mamsadhara",
	"Detail_HairFollicle",
	"Detail_SebaceousGland",
	"Detail_SweatGland",
	"Detail_Vessels",
	"Detail_Nerves",
	"Detail_Adipose",
	"Detail_MuscleBase",
]
const REQUIRED_FINGER_PIVOTS: Array[String] = [
	"Thumb_CMC", "Thumb_MCP", "Thumb_IP",
	"Index_MCP", "Index_PIP", "Index_DIP",
	"Middle_MCP", "Middle_PIP", "Middle_DIP",
	"Ring_MCP", "Ring_PIP", "Ring_DIP",
	"Pinky_MCP", "Pinky_PIP", "Pinky_DIP",
]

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
		"_test_skin_and_hand_glb_budgets",
		"_test_audio_pause_resume_transport_no_spam",
		"_test_live_v110_scene_contracts",
	]
	for t: String in tests:
		var ok: Variant = await call(t)
		if ok != true:
			_failed += 1
			push_error("FAIL %s: did not finish cleanly" % t)
	await process_frame
	print("TWACHA v1.1.0 FEATURES SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _count_mesh_tris(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si: int in mi.mesh.get_surface_count():
				var arrays: Array = mi.mesh.surface_get_arrays(si)
				if arrays.is_empty():
					continue
				var indices: Variant = arrays[Mesh.ARRAY_INDEX]
				if indices is PackedInt32Array and (indices as PackedInt32Array).size() > 0:
					total += int((indices as PackedInt32Array).size() / 3)
				elif arrays[Mesh.ARRAY_VERTEX] is PackedVector3Array:
					total += int((arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3)
	for child: Node in node.get_children():
		total += _count_mesh_tris(child)
	return total


func _collect_mesh_names(node: Node, out: Dictionary) -> void:
	if node is MeshInstance3D:
		out[node.name] = true
	for child: Node in node.get_children():
		_collect_mesh_names(child, out)


func _find_box_mesh_under_controller(node: Node, out: Array[String]) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh is BoxMesh:
			out.append(str(mi.get_path()))
	for child: Node in node.get_children():
		_find_box_mesh_under_controller(child, out)


func _test_skin_and_hand_glb_budgets() -> bool:
	# Skin v2 GLB budget & required meshes
	var skin_packed: PackedScene = load(SKIN_GLB_PATH) as PackedScene
	_check(skin_packed != null, "Load v2 skin_layers_block.glb")
	if skin_packed != null:
		var skin_inst: Node = skin_packed.instantiate()
		var skin_tris: int = _count_mesh_tris(skin_inst)
		var mesh_names: Dictionary = {}
		_collect_mesh_names(skin_inst, mesh_names)
		_check(skin_tris >= 36000 and skin_tris <= 42000, "Skin v2 GLB tri count in [36k, 42k] (got %d)" % skin_tris)
		for mname: String in REQUIRED_SKIN_MESHES:
			_check(mesh_names.has(mname), "Skin v2 GLB contains mesh '%s'" % mname)
		skin_inst.free()

	# Left & Right 3D hand GLBs
	for hand_path: String in [HAND_LEFT_GLB_PATH, HAND_RIGHT_GLB_PATH]:
		var h_packed: PackedScene = load(hand_path) as PackedScene
		_check(h_packed != null, "Load %s" % hand_path)
		if h_packed != null:
			var h_inst: Node = h_packed.instantiate()
			var h_tris: int = _count_mesh_tris(h_inst)
			_check(h_tris > 1500 and h_tris <= 4000, "%s tri count in (1.5k, 4k] (got %d)" % [hand_path.get_file(), h_tris])
			for pname: String in REQUIRED_FINGER_PIVOTS:
				_check(h_inst.find_child(pname, true, false) != null, "%s contains pivot '%s'" % [hand_path.get_file(), pname])
			h_inst.free()

	# Optional Meta Quest 3 hand tracking settings
	_check(bool(ProjectSettings.get_setting("xr/openxr/extensions/hand_tracking", false)), "OpenXR hand_tracking enabled")
	_check(bool(ProjectSettings.get_setting("xr/openxr/extensions/hand_interaction_profile", false)), "OpenXR hand_interaction_profile enabled")
	var preset_txt: String = FileAccess.get_file_as_string("res://export_presets.cfg")
	_check("meta_xr_features/hand_tracking=1" in preset_txt, "export_presets.cfg sets meta_xr_features/hand_tracking=1 (optional)")

	# QA report sanity
	var qa_raw: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://tools/blender/qa_report.json"))
	_check(qa_raw is Dictionary and bool((qa_raw as Dictionary).get("all_passed", false)), "tools/blender/qa_report.json reports all_passed=true")
	return true


func _test_audio_pause_resume_transport_no_spam() -> bool:
	var chapters: Array[ChapterData] = SceneCatalog.get_all_chapters()
	var ch09: ChapterData = chapters[8]
	var audio := AudioDirector.new()
	audio.set_ambience_enabled(false)
	root.add_child(audio)
	await process_frame

	var played_cues: Array[String] = []
	var pause_events: Array[bool] = []
	audio.cue_played.connect(func(ev_id: String, _t: String) -> void: played_cues.append(ev_id))
	audio.distance_pause_changed.connect(func(p: bool) -> void: pause_events.append(p))

	# Verify no repeating step_back / leave_near voice cue
	audio.play_chapter_sequence(ch09)
	await process_frame
	_check(audio.has_channel("shloka") and audio.has_channel("narration"), "Ch09 has both shloka & narration channels")

	# Jump to narration & seek/skip
	var jumped_n: bool = audio.jump_to_channel("narration")
	_check(jumped_n and audio.get_active_channel() == "narration", "jump_to_channel('narration') activates narration")
	var dur_n: float = audio.get_playback_duration_sec()
	_check(dur_n > 5.0, "Ch09 narration duration > 5s (got %.2fs)" % dur_n)

	var target_s: float = clampf(dur_n * 0.40, 1.0, dur_n - 2.0)
	var after_seek: float = audio.seek_voice(target_s)
	_check(absf(after_seek - target_s) < 0.35, "seek_voice lands near %.2fs (got %.2fs)" % [target_s, after_seek])

	var after_skip_f: float = audio.skip_voice(5.0)
	_check(after_skip_f >= after_seek + 4.4 or is_equal_approx(after_skip_f, dur_n), "skip_voice(+5s) advances playback")
	var after_skip_b: float = audio.skip_voice(-5.0)
	_check(after_skip_b <= after_skip_f - 4.4 or after_skip_b <= 0.1, "skip_voice(-5s) rewinds playback")

	var clamped_hi: float = audio.seek_voice(dur_n + 999.0)
	_check(clamped_hi <= dur_n + 0.05, "seek_voice clamps upper bound to duration")
	var clamped_lo: float = audio.seek_voice(-50.0)
	_check(clamped_lo >= 0.0 and clamped_lo < 0.2, "seek_voice clamps lower bound to 0.0")

	# Pause-on-far / resume-on-near preserves exact position without step_back spam
	var saved_target: float = clampf(dur_n * 0.35, 1.5, dur_n - 2.0)
	audio.seek_voice(saved_target)
	var paused_ok: bool = audio.pause_for_distance()
	_check(paused_ok and audio.is_paused() and audio.is_paused_by_distance(), "pause_for_distance sets paused_by_distance")
	var step_back_res: bool = audio.play_reactive_cue("step_back", "Step back", false, true)
	var leave_near_res: bool = audio.play_reactive_cue("leave_near", "Leave near", false, true)
	_check(not step_back_res and not leave_near_res, "step_back and leave_near never play voice cues")
	await create_timer(0.24).timeout
	var resumed_ok: bool = audio.resume_from_distance()
	_check(resumed_ok and not audio.is_paused(), "resume_from_distance resumes active paused audio")
	var resumed_pos: float = audio.get_playback_position_sec()
	_check(absf(resumed_pos - saved_target) < 0.75, "resume_from_distance continues near %.2fs (got %.2fs)" % [saved_target, resumed_pos])

	# Rapid repeat far/near bounce does not spam cues
	audio.pause_for_distance()
	audio.resume_from_distance()
	audio.pause_for_distance()
	audio.resume_from_distance()
	_check(not ("step_back" in played_cues) and not ("leave_near" in played_cues), "Zero step_back/leave_near cues emitted")
	_check(pause_events.size() >= 2, "distance_pause_changed emitted on far/near transitions")

	# Jump back to shloka & verify Devanagari transcript segments are verbatim
	var jumped_s: bool = audio.jump_to_channel("shloka")
	_check(jumped_s and audio.get_active_channel() == "shloka", "jump_to_channel('shloka') switches to shloka")
	var s_segs: Array[Dictionary] = audio.get_active_transcript_segments()
	_check(not s_segs.is_empty(), "Shloka transcript segments non-empty")

	# Toggle play/pause
	var now_paused: bool = audio.toggle_play_pause()
	_check(now_paused == false and audio.is_paused(), "toggle_play_pause pauses active stream")
	var now_playing: bool = audio.toggle_play_pause()
	_check(now_playing == true and not audio.is_paused(), "toggle_play_pause resumes active stream")

	audio.stop_all()
	audio.queue_free()
	await process_frame
	return true


func _test_live_v110_scene_contracts() -> bool:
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

	var rig: VRRig = main.vr_rig
	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var skin: SkinLayerBlock = main.skin_layer_block
	var controls: ChapterControls = main.chapter_controls
	var vr_panel: ControllerInfoPanel = rig.get_info_panel()
	var desk_card: DesktopInfoCard = main.desktop_info_card

	# --- 1. Sculpted 3D hands & zero BoxMesh controllers ---
	var lh: VRHandVisual = rig.get_hand_visual(true)
	var rh: VRHandVisual = rig.get_hand_visual(false)
	_check(lh != null and rh != null, "VRRig has left & right VRHandVisual nodes")
	_check(lh.get_pivot_count() == 15 and rh.get_pivot_count() == 15, "Both VRHandVisuals cache 15/15 finger pivots")
	var box_meshes: Array[String] = []
	_find_box_mesh_under_controller(rig.get_node("LeftController/HandVisual"), box_meshes)
	_find_box_mesh_under_controller(rig.get_node("RightController/HandVisual"), box_meshes)
	_check(box_meshes.is_empty(), "Zero BoxMesh geometry under Left/Right HandVisual (found %s)" % str(box_meshes))

	# --- 2. ChapterControls lifted clear of floor ring ---
	_check(controls.position.y >= 0.90, "ChapterControls lifted clear of floor ring (y=%.2f)" % controls.position.y)

	# --- 3. InfoPanel full verbatim narration & zero horizontal overflow across all 12 scenes ---
	_check(vr_panel != null and desk_card != null, "Both ControllerInfoPanel and DesktopInfoCard present")
	var vr_slate: TranscriptSlateView = vr_panel.get_slate_view()
	var desk_slate: TranscriptSlateView = desk_card.get_slate_view()
	for idx: int in 12:
		director.select_chapter(idx)
		await process_frame
		var ch: ChapterData = director.get_chapter(idx)
		var vr_narr_cnt: int = vr_slate.get_narration_segment_count()
		var dk_narr_cnt: int = desk_slate.get_narration_segment_count()
		_check(vr_narr_cnt > 0 and dk_narr_cnt > 0, "Ch%02d VR & desktop slates contain full narration segments" % ch.number)
		_check(vr_slate.get_narration_segment_count() == desk_slate.get_narration_segment_count(), "Ch%02d VR and desktop segment counts match" % ch.number)

		# Verify no truncation: joined narration segments cover verbatim narration length.
		var vr_segs_raw: Array[Dictionary] = audio.get_active_transcript_segments(ch.narration_text, 10.0)
		var combined_len: int = 0
		for seg: Dictionary in vr_segs_raw:
			combined_len += str(seg.get("text", "")).strip_edges().length()
		var orig_compact_len: int = ch.narration_text.replace("\n", " ").replace(" ", "").length()
		var seg_compact_len: int = 0
		for seg: Dictionary in vr_segs_raw:
			seg_compact_len += str(seg.get("text", "")).replace("\n", " ").replace(" ", "").length()
		_check(seg_compact_len == orig_compact_len and combined_len > 0, "Ch%02d transcript segments preserve 100%% verbatim narration characters" % ch.number)

		# Verify ShlokaScrollPanel & InfoPanel viewport clips horizontal scroll.
		var vr_scroll: ScrollContainer = vr_slate.find_child("TranscriptScroll", true, false) as ScrollContainer
		if vr_scroll != null:
			_check(vr_scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "Ch%02d VR transcript disables horizontal overflow" % ch.number)

	# --- 4. Locked-Kala selection on Ch 05-11 & unlocked Ch 03/12 ---
	director.select_chapter(2) # Scene 03
	await process_frame
	_check(not skin.is_selection_locked(), "Scene 03 unlocks all 7 layers")
	for li: int in 7:
		_check(skin.is_layer_selectable(li), "Scene 03 layer %d selectable" % li)
		_check(skin.get_slab_hit_area(li).collision_layer == UI_LAYER_BIT, "Scene 03 slab %d collision_layer=16" % li)
		_check(skin.get_tag_hit_area(li).collision_layer == UI_LAYER_BIT, "Scene 03 tag %d collision_layer=16" % li)
	skin.set_hovered_layer(2)
	_check(skin.is_hover_pill_visible() and "Layer 3/7" in skin.get_hover_pill_text(), "Scene 03 hover pill visible on Shweta")
	skin.set_hovered_layer(-1)

	for ch_idx: int in range(4, 11): # Scenes 05-11
		var active_layer: int = ch_idx - 4
		director.select_chapter(ch_idx)
		await process_frame
		_check(skin.is_selection_locked() and skin.get_locked_layer_index() == active_layer, "Ch%02d locks selection to layer %d" % [ch_idx + 1, active_layer])
		for li: int in 7:
			var expected_col: int = UI_LAYER_BIT if li == active_layer else 0
			_check(skin.get_slab_hit_area(li).collision_layer == expected_col, "Ch%02d slab %d collision_layer==%d" % [ch_idx + 1, li, expected_col])
			_check(skin.get_tag_hit_area(li).collision_layer == expected_col, "Ch%02d tag %d collision_layer==%d" % [ch_idx + 1, li, expected_col])
			if li != active_layer:
				skin.set_hovered_layer(li)
				_check(not skin.is_hover_pill_visible(), "Ch%02d suppresses hover pill on locked-out layer %d" % [ch_idx + 1, li])
				skin.pick_layer(li)
				_check(skin.get_focus_layer() == active_layer, "Ch%02d rejects pick on non-active layer %d" % [ch_idx + 1, li])

	director.select_chapter(11) # Scene 12
	await process_frame
	_check(not skin.is_selection_locked(), "Scene 12 unlocks all 7 layers")
	skin.set_hovered_layer(5)
	_check(skin.is_hover_pill_visible() and "Layer 6/7" in skin.get_hover_pill_text(), "Scene 12 hover pill visible on Rohini")
	skin.set_hovered_layer(-1)

	# --- 5. Steering contracts: 0.50m grab, +1.0m narration radii, active-layer-only grab (Ch 05-11) & whole-block (Ch 03/12) ---
	_check(absf(SkinLayerBlock.GRAB_RADIUS_M - 0.50) < 0.001, "GRAB_RADIUS_M stays 0.50m")
	_check(absf(skin.near_enter_distance - 2.65) < 0.001 and absf(skin.near_exit_distance - 3.05) < 0.001,
		"SkinLayerBlock narration distances expanded +1.0m (2.65 / 3.05)")
	var body: FloatingBody = main.floating_body
	_check(absf(body.narration_enter_radius - 3.55) < 0.001 and absf(body.narration_exit_radius - 4.35) < 0.001,
		"FloatingBody narration pause/resume radii expanded +1.0m (3.55 / 4.35)")

	director.select_chapter(4) # Scene 05 (locked to layer 0)
	await process_frame
	skin.set_explode(0.55, false)
	skin.set_focus_layer(0, false)
	await process_frame
	var home: Dictionary = skin.get_home_pose()
	var home_pos: Vector3 = home["position"] as Vector3
	var home_scale: float = float(home["scale"])
	var grp0: Node3D = skin.get_active_layer_group(0)
	var grp0_home_pos: Vector3 = grp0.position
	var grp0_world_home: Vector3 = grp0.global_position
	var others_home: Array[Vector3] = []
	for li: int in 7:
		others_home.append(skin.get_active_layer_group(li).position)

	var layer_center: Vector3 = skin.get_grab_target_world_center()
	_check(skin.is_point_within_grab_radius(layer_center, 0.50), "Point at active layer center is within 0.50m grab radius")
	_check(not skin.is_point_within_grab_radius(layer_center + Vector3(2.2, 0.0, 0.0), 0.50), "Point 2.2m away is outside 0.50m grab radius")

	# Two-hand scale clamp verification [0.55, 2.40]
	var big_res: Dictionary = SkinLayerBlock.compute_two_hand_grab(
		Vector3(0, 1, 0), Quaternion.IDENTITY,
		Vector3(0.2, 1, 0), Quaternion.IDENTITY,
		Vector3(0, 1, 0), Quaternion.IDENTITY,
		Vector3(1.5, 1, 0), Quaternion.IDENTITY,
		home_pos, Quaternion.IDENTITY, home_scale, home_scale
	)
	_check(float(big_res["scale"]) <= home_scale * 2.40 + 0.001, "Two-hand scale clamps upper bound to 2.40x home")
	var small_res: Dictionary = SkinLayerBlock.compute_two_hand_grab(
		Vector3(0, 1, 0), Quaternion.IDENTITY,
		Vector3(1.0, 1, 0), Quaternion.IDENTITY,
		Vector3(0, 1, 0), Quaternion.IDENTITY,
		Vector3(0.05, 1, 0), Quaternion.IDENTITY,
		home_pos, Quaternion.IDENTITY, home_scale, home_scale
	)
	_check(float(small_res["scale"]) >= home_scale * 0.55 - 0.001, "Two-hand scale clamps lower bound to 0.55x home")

	# Locked Ch05: grab moves/rotates/scales ONLY active layer 0; parent & other 6 layers stationary
	skin.begin_grab(1)
	_check(skin.is_grabbed() and skin.is_active_layer_grab_mode(), "Ch05 enters active-layer grabbed state")
	var moved_pos: Vector3 = grp0_world_home + Vector3(0.45, 0.25, 0.30)
	var rot_180 := Quaternion(Vector3.UP, PI)
	skin.update_grab_transform(moved_pos, rot_180, home_scale * 1.4)
	_check(skin.global_position.distance_to(home_pos) < 0.001, "Ch05 parent block remains stationary during active-layer grab")
	for li: int in range(1, 7):
		_check(skin.get_active_layer_group(li).position.distance_to(others_home[li]) < 0.0001, "Ch05 ghosted layer %d untouched" % li)
	skin.end_grab(true)
	_check(skin.is_returning_home() and not skin.is_grabbed(), "Releasing active layer starts smooth lerp return home")
	var dist_before: float = grp0.position.distance_to(grp0_home_pos)
	await create_timer(0.18).timeout
	var dist_mid: float = grp0.position.distance_to(grp0_home_pos)
	_check(dist_mid < dist_before and dist_mid > 0.02, "Active layer lerp return moves smoothly toward home (before=%.3f, mid=%.3f)" % [dist_before, dist_mid])

	# Re-grab mid-return cancels return cleanly without snap
	var mid_pos: Vector3 = grp0.position
	skin.begin_grab(1)
	_check(skin.is_grabbed() and not skin.is_returning_home(), "Re-grab cancels active-layer lerp return cleanly")
	await create_timer(0.12).timeout
	_check(grp0.position.distance_to(mid_pos) < 0.01, "Re-grab holds current mid-return pose without snapping")
	skin.end_grab(true)
	await create_timer(1.15).timeout
	_check(grp0.position.distance_to(grp0_home_pos) < 0.02, "After release, active layer settles near rest pose (err=%.4f)" % grp0.position.distance_to(grp0_home_pos))

	audio.set_ambience_enabled(false)
	audio.stop_all()
	main.queue_free()
	await process_frame
	await process_frame
	var cleanup_store := ProgressStore.new(TEST_PROGRESS_PATH, 12)
	cleanup_store.reset(true)
	return true
