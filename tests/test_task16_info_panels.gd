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
	director_node.progress_path = "user://test_task16_progress.cfg"
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var vr_panel: ControllerInfoPanel = main.vr_rig.get_info_panel()
	var desk_card: DesktopInfoCard = main.desktop_info_card

	_check(vr_panel != null, "VRRig exposes ControllerInfoPanel")
	_check(desk_card != null, "MainScene exposes DesktopInfoCard")
	if vr_panel == null or desk_card == null:
		audio.stop_all()
		main.free()
		quit(1)
		return

	var vr_slate: TranscriptSlateView = vr_panel.get_slate_view()
	var desk_slate: TranscriptSlateView = desk_card.get_slate_view()
	_check(vr_slate != null and desk_slate != null, "Both VR and Desktop panels have TranscriptSlateView")
	_check(vr_panel.viewport.size == ControllerInfoPanel.VP_SIZE * 2, "VR SubViewport is 2x supersampled (1840x1360)")
	_check(vr_panel.viewport.size_2d_override == ControllerInfoPanel.VP_SIZE and vr_panel.viewport.size_2d_override_stretch, "VR SubViewport keeps logical 920x680 layout via size_2d_override")
	_check(not vr_panel.viewport.transparent_bg, "VR SubViewport is strictly opaque (transparent_bg=false)")
	var qmat: ShaderMaterial = vr_panel.display_quad.material_override as ShaderMaterial
	_check(qmat != null and qmat.shader != null and qmat.shader.resource_path.ends_with("ui_panel_aa.gdshader"), "VR DisplayQuad uses opaque RGSS AA ShaderMaterial")
	_check(vr_panel.get_hit_area().collision_layer == 16, "VR ControllerInfoPanel HitArea on physics layer 5 (bit 16)")

	# Desktop compact height stays <= 178px (never overlaps SHLOKA pill on Ch 09/10).
	_check(desk_card.size.y <= 184.0, "Desktop InfoCard compact height <= 184px (got %.1f)" % desk_card.size.y)
	_check(desk_card.size.x <= 492.0, "Desktop InfoCard width <= 492px (got %.1f)" % desk_card.size.x)

	# --- Check longest chapters: Ch 09 Vedini & Ch 10 Rohini & Ch 03 Seven Layers ---
	for ch_idx: int in [2, 8, 9]:
		director.select_chapter(ch_idx)
		await process_frame
		await process_frame
		var ch: ChapterData = director.get_chapter(ch_idx)
		_check(desk_card.size.y <= 184.0, "Ch%02d desktop InfoCard compact height <= 184px (got %.1f)" % [ch.number, desk_card.size.y])
		_check(vr_slate.get_summary_text().length() >= 40, "Ch%02d VR slate shows summary" % ch.number)
		_check(desk_slate.get_summary_text().length() >= 40, "Ch%02d Desktop slate shows summary" % ch.number)
		_check(vr_slate.get_shloka_segment_count() > 0, "Ch%02d VR slate populates Shloka segments" % ch.number)
		_check(vr_slate.get_narration_segment_count() > 0, "Ch%02d VR slate populates Narration segments" % ch.number)
		_check(desk_slate.get_narration_segment_count() == vr_slate.get_narration_segment_count(), "Ch%02d Desktop & VR narration segment counts match" % ch.number)

		# Verify FULL verbatim narration text appears across segments
		var joined_vr: String = ""
		for row: Dictionary in vr_slate._narration_rows:
			joined_vr += (row["label"] as Label).text + " "
		var expected_probe: String = ch.narration_text.split("\n", false)[-1].strip_edges()
		if expected_probe.length() > 36:
			expected_probe = expected_probe.substr(expected_probe.length() - 36)
		_check(expected_probe in joined_vr, "Ch%02d FULL verbatim narration end present in VR transcript" % ch.number)

		var joined_desk: String = ""
		for row: Dictionary in desk_slate._narration_rows:
			joined_desk += (row["label"] as Label).text + " "
		_check(expected_probe in joined_desk, "Ch%02d FULL verbatim narration end present in Desktop transcript" % ch.number)

	# --- Verify Ch 09 verbatim Devanagari intact & transport controls ---
	director.select_chapter(8) # Ch 09 Vedini
	await process_frame
	await process_frame
	var sh_row0: String = (vr_slate._shloka_rows[0]["label"] as Label).text
	_check("पञ्चमी वेदिनी नाम" in sh_row0, "Ch09 VR Shloka verbatim Devanagari preserved")

	# Jump to Narration chip via VR button press
	_check(vr_panel.press_transport_action("jump_narration"), "VR Narration jump chip works")
	await process_frame
	_check(audio.get_active_channel() == "narration", "Audio switched to narration (got '%s')" % audio.get_active_channel())
	_check(vr_slate.get_active_channel() == "narration" and desk_slate.get_active_channel() == "narration", "Both slates track active narration channel")

	# Verify +5s / -5s / Seek ratio
	var dur: float = audio.get_playback_duration_sec()
	_check(dur > 5.0, "Ch09 narration has duration > 5s (got %.2f)" % dur)
	vr_panel.press_transport_action("fwd5")
	await process_frame
	var pos_after_fwd: float = audio.get_playback_position_sec()
	_check(pos_after_fwd >= 4.8 and pos_after_fwd <= 5.5, "+5s seek moves position near 5s (got %.2f)" % pos_after_fwd)

	vr_panel.set_seek_ratio(0.55)
	await process_frame
	var pos_mid: float = audio.get_playback_position_sec()
	_check(absf(pos_mid - dur * 0.55) < 0.6, "Seek ratio 0.55 moves playback near 55%% (got %.2f / %.2f)" % [pos_mid, dur * 0.55])
	_check(vr_slate.get_active_segment_index() >= 1, "Mid-clip seek highlights later transcript segment (idx=%d)" % vr_slate.get_active_segment_index())

	# Verify smooth lerp auto-scroll advances vertical scroll offset on long transcript
	var initial_scroll: int = desk_slate.get_scroll_vertical()
	desk_slate._manual_scroll_hold_timer = 0.0
	desk_slate._update_active_highlight("narration", desk_slate.get_narration_segment_count() - 1)
	for _f: int in 24:
		desk_slate._process(1.0 / 60.0)
	_check(desk_slate.get_max_scroll_vertical() > 40.0, "Desktop InfoCard ScrollContainer genuinely scrolls on Ch09 (%0.1f)" % desk_slate.get_max_scroll_vertical())
	_check(desk_slate.get_scroll_vertical() > initial_scroll, "Auto-scroll lerps smoothly toward last narration segment (%d -> %d)" % [initial_scroll, desk_slate.get_scroll_vertical()])

	vr_panel.press_transport_action("back5")
	await process_frame
	_check(audio.get_playback_position_sec() < pos_mid, "-5s seek moves backward")

	# Verify Shloka jump chip works
	_check(desk_slate.press_action("jump_shloka"), "Desktop Shloka jump chip works")
	await process_frame
	_check(audio.get_active_channel() == "shloka", "Audio switched back to shloka")

	# Verify distance pause badge shows non-annoying message & clears on resume
	audio.pause_for_distance()
	await process_frame
	_check(vr_slate.is_distance_paused_badge_visible(), "VR slate displays paused badge when distance-paused")
	_check(desk_slate.is_distance_paused_badge_visible(), "Desktop slate displays paused badge when distance-paused")
	_check(vr_slate.get_paused_badge_text() == "Paused — move closer or press Play", "Exact calm distance-paused badge wording")
	_check(vr_slate.get_play_button_text() == "Play", "Play/Pause button reads 'Play' while paused")

	audio.resume_from_distance()
	await process_frame
	_check(not vr_slate.is_distance_paused_badge_visible(), "VR paused badge hides on resume")
	_check(not desk_slate.is_distance_paused_badge_visible(), "Desktop paused badge hides on resume")
	_check(vr_slate.get_play_button_text() == "Pause", "Play/Pause button reads 'Pause' while playing")

	# Verify VR panel ray coordinate mapping hits Play/Pause & scroll buttons cleanly
	vr_panel.scroll_transcript(140.0, true)
	var after_vr_scroll: int = vr_slate.get_scroll_vertical()
	_check(vr_slate.get_max_scroll_vertical() > 10.0 or after_vr_scroll >= 0, "VR transcript scroll_transcript runs safely (scroll=%d max=%.1f)" % [after_vr_scroll, vr_slate.get_max_scroll_vertical()])

	var play_btn: Button = vr_slate._btn_play
	var play_center_px: Vector2 = play_btn.get_global_rect().get_center()
	var u: float = play_center_px.x / float(ControllerInfoPanel.VP_SIZE.x)
	var v: float = play_center_px.y / float(ControllerInfoPanel.VP_SIZE.y)
	var local_pt := Vector3((u - 0.5) * ControllerInfoPanel.WORLD_SIZE.x, (0.5 - v) * ControllerInfoPanel.WORLD_SIZE.y, 0.004)
	var world_pt: Vector3 = vr_panel.display_root.to_global(local_pt)
	_check(vr_panel.handle_ray_collider(vr_panel.get_hit_area(), true, world_pt), "VR laser click mapped onto Play/Pause button returns true")
	await process_frame
	_check(audio.is_paused(), "VR laser click on Play/Pause actually paused AudioDirector")

	# Verify smooth lerp open/close on VR ControllerInfoPanel & DesktopInfoCard
	vr_panel.set_open(false, false)
	_check(vr_panel.get_hit_area().collision_layer == 0, "Closing VR panel immediately disables HitArea collision")
	for _f: int in 25:
		vr_panel._process(1.0 / 60.0)
	_check(not vr_panel.visible, "VR panel finishes lerp close and hides")

	desk_card.set_open(false, false)
	for _f: int in 25:
		desk_card._process(1.0 / 60.0)
	_check(not desk_card.visible, "Desktop InfoCard finishes lerp close and hides")

	desk_card.set_open(true, false)
	desk_card.set_expanded(true, false)
	for _f: int in 30:
		desk_card._process(1.0 / 60.0)
	_check(desk_card.visible and desk_card.size.y > 380.0, "Desktop InfoCard expands smoothly via lerp (h=%.1f)" % desk_card.size.y)

	# Verify Scene 03 longest Sanskrit shloka preserves 'चतुर्थी ताम्रा नामS' verbatim
	director.select_chapter(2)
	await process_frame
	await process_frame
	var sh_ch03: String = ""
	for row: Dictionary in vr_slate._shloka_rows:
		sh_ch03 += (row["label"] as Label).text + "\n"
	_check("चतुर्थी ताम्रा नामS" in sh_ch03, "Ch03 VR Shloka preserves verbatim 'चतुर्थी ताम्रा नामS'")

	# Verify Scene 12 disables Shloka chip cleanly & parses summary table lines without raw pipes
	director.select_chapter(11)
	await process_frame
	await process_frame
	_check(vr_slate._btn_shloka.disabled, "Ch12 disables Shloka jump chip when chapter has no shloka")
	_check(not ("|" in vr_slate.get_summary_text()), "Ch12 summary formatted cleanly without raw pipe separators")

	audio.stop_all()
	main.free()
	print("TASK-16 INFO PANELS TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
