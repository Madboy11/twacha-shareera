extends SceneTree

# godot --headless --path . --script res://tests/test_task15_audio_v110.gd

const TEST_PROGRESS_PATH: String = "user://test_task15_progress.cfg"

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
	await _test_distance_pause_resume_and_no_spam()
	await _test_approach_once_per_session()
	await _test_manual_pause_wins_and_cue_isolation()
	await _test_transport_seek_skip_and_channel_jump()
	await _test_transcript_segments_verbatim()
	await _test_main_scene_distance_wiring()
	var abs_tmp: String = ProjectSettings.globalize_path(TEST_PROGRESS_PATH)
	if FileAccess.file_exists(abs_tmp):
		DirAccess.remove_absolute(abs_tmp)
	print("TASK-15 AUDIO v1.1.0 TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_distance_pause_resume_and_no_spam() -> void:
	var dir := AudioDirector.new()
	dir.auto_start_ambience = false
	root.add_child(dir)
	await process_frame

	var cues_seen: Array[String] = []
	var dist_events: Array[bool] = []
	var transport_count: Array[int] = [0]
	var subtitles: Array[String] = []
	dir.cue_played.connect(func(ev: String, _txt: String) -> void: cues_seen.append(ev))
	dir.distance_pause_changed.connect(func(paused: bool) -> void: dist_events.append(paused))
	dir.transport_updated.connect(func(_ch: String, _p: float, _d: float, _pl: bool, _pa: bool) -> void:
		transport_count[0] = int(transport_count[0]) + 1
	)
	dir.subtitle_changed.connect(func(spk: String, _txt: String) -> void: subtitles.append(spk))

	var ch05: ChapterData = SceneCatalog.get_chapter(4)
	_check(ch05 != null, "Ch05 Avabhasini loads")
	dir.play_chapter_sequence(ch05)
	_check(dir.get_active_channel() == "shloka", "Ch05 starts on shloka")
	var dur: float = dir.get_playback_duration_sec()
	_check(dur > 2.0, "Ch05 shloka duration > 2.0s (got %.2f)" % dur)

	var seek_target: float = minf(3.25, dur * 0.5)
	var actual_seek: float = dir.seek_voice(seek_target)
	_check(absf(actual_seek - seek_target) < 0.01, "seek_voice moves to %.2f" % seek_target)

	# Pause on walk-away
	_check(dir.pause_for_distance(), "pause_for_distance pauses active shloka")
	_check(dir.is_paused(), "is_paused() true after walk-away")
	_check(dir.is_paused_by_distance(), "is_paused_by_distance() true after walk-away")
	_check(dir.get_distance_state() == "paused_far", "distance state is 'paused_far'")
	_check(not dir.is_playing_voice(), "is_playing_voice() false immediately on pause")
	_check(dir._paused_chapter_id == ch05.id, "saved _paused_chapter_id matches Ch05")
	_check(dir._paused_channel == "shloka", "saved _paused_channel is 'shloka'")
	_check(dir._paused_stream != null, "saved _paused_stream non-null")
	_check(absf(dir._paused_pos - seek_target) < 0.25, "saved _paused_pos preserves timestamp (got %.2f)" % dir._paused_pos)
	_check(dir._paused_text == ch05.shloka_text, "saved _paused_text matches verbatim shloka")
	_check(dist_events.size() == 1 and dist_events[0] == true, "distance_pause_changed(true) emitted")
	_check(not dir.pause_for_distance(), "duplicate pause_for_distance is a no-op")
	_check(not dir.play_reactive_cue("approach_body"), "approach_body blocked while paused_far")
	_check(not dir.play_reactive_cue("step_back"), "direct step_back cue blocked")
	_check(not dir.play_reactive_cue("leave_near"), "direct leave_near cue blocked")

	# Wait past 0.18s linear fade-out and verify stopped cleanly without advancing to narration.
	await create_timer(0.26).timeout
	_check(dir.is_paused_by_distance(), "still paused_far after fade-out completes")
	_check(dir.get_active_channel() == "shloka", "fade-out stop did not advance past shloka")
	_check(dir._voice_player.playing == false, "VoicePlayer stopped after 0.18s fade-out")
	_check(absf(dir.get_voice_gain() - 1.0) < 0.01, "voice gain reset cleanly after stop")
	var saved_before_resume: float = dir._paused_pos

	# Resume on walk-near and confirm exact saved pos + fade-in + zero approach_body/step_back cues.
	_check(dir.resume_from_distance(), "resume_from_distance succeeds")
	_check(not dir.is_paused(), "is_paused() false after resume")
	_check(not dir.is_paused_by_distance(), "is_paused_by_distance() false after resume")
	_check(dir.get_distance_state() == "normal", "distance state returns to 'normal'")
	_check(dir.get_voice_gain() < 0.5, "fade-in starts smoothly from low gain (got %.2f)" % dir.get_voice_gain())
	_check(absf(dir.get_playback_position_sec() - saved_before_resume) < 0.25, "resumes from exact saved pos (got %.2f vs %.2f)" % [dir.get_playback_position_sec(), saved_before_resume])
	await create_timer(0.22).timeout
	_check(dir.get_voice_gain() > 0.95, "fade-in completes near 1.0 gain (got %.2f)" % dir.get_voice_gain())

	# Repeated far/near bounces emit 0 step_back voice cues and non-repeating Paused subtitle hint.
	var paused_hints_before: int = subtitles.count("Paused")
	for _i: int in 4:
		_check(dir.pause_for_distance(), "bounce pause succeeds")
		await create_timer(0.05).timeout # Test mid-fade resume cancellation!
		_check(dir.resume_from_distance(), "mid-fade bounce resume succeeds")
		await create_timer(0.05).timeout
	_check(subtitles.count("Paused") == paused_hints_before, "Paused subtitle hint does not repeat on bounces")
	_check(not ("step_back" in cues_seen) and not ("leave_near" in cues_seen), "Zero step_back/leave_near cue_played across bounces")
	_check(not ("approach_body" in cues_seen), "Zero approach_body cue_played across resume bounces")
	_check(int(transport_count[0]) >= 5, "transport_updated emitted repeatedly")

	# Chapter switch resets paused-by-distance cleanly.
	_check(dir.pause_for_distance(), "pause before chapter switch")
	var ch06: ChapterData = SceneCatalog.get_chapter(5)
	dir.play_chapter_sequence(ch06)
	_check(not dir.is_paused(), "chapter switch clears is_paused()")
	_check(not dir.is_paused_by_distance(), "chapter switch clears is_paused_by_distance()")
	_check(dir.get_distance_state() == "normal", "chapter switch resets distance state")
	_check(dir.is_playing_voice(), "new chapter starts playing")

	dir.stop_all()
	dir.queue_free()
	await process_frame


func _test_approach_once_per_session() -> void:
	var dir := AudioDirector.new()
	dir.auto_start_ambience = false
	root.add_child(dir)
	await process_frame

	var cues_seen: Array[String] = []
	dir.cue_played.connect(func(ev: String, _txt: String) -> void: cues_seen.append(ev))

	# Blocking during paused_far must NOT consume the once-per-session token.
	var ch01: ChapterData = SceneCatalog.get_chapter(0)
	dir.play_chapter_sequence(ch01)
	dir.pause_for_distance()
	_check(not dir.play_reactive_cue("approach_body", "", true), "approach_body blocked when paused_far even with ignore_cooldown")
	dir.stop_all()

	_check(dir.play_reactive_cue("approach_body"), "First idle approach_body plays once per session")
	dir.reset_cooldowns()
	_check(not dir.play_reactive_cue("approach_body", "", true), "Second approach_body blocked even after reset_cooldowns + ignore_cooldown")
	_check(not dir.play_reactive_cue("enter_near", "", true), "enter_near alias also blocked after once-per-session")
	_check(cues_seen.count("approach_body") == 1, "Exactly 1 approach_body emitted per session")

	dir.stop_all()
	dir.queue_free()
	await process_frame


func _test_manual_pause_wins_and_cue_isolation() -> void:
	var dir := AudioDirector.new()
	dir.auto_start_ambience = false
	root.add_child(dir)
	await process_frame

	var ch07: ChapterData = SceneCatalog.get_chapter(6)
	dir.play_chapter_sequence(ch07)
	dir.jump_to_channel("narration")
	var target: float = minf(2.5, dir.get_playback_duration_sec() * 0.4)
	dir.seek_voice(target)

	_check(dir.pause_voice(0.0), "manual pause_voice works")
	_check(dir.is_paused() and not dir.is_paused_by_distance(), "manual pause does not set distance flag")
	_check(not dir.pause_for_distance(), "pause_for_distance does not overwrite manual pause")
	_check(not dir.resume_from_distance(), "resume_from_distance does not override manual pause")
	_check(not dir.play_reactive_cue("rotate_inspect", "", true, false), "non-interrupting cue blocked while paused")
	_check(absf(dir._paused_pos - target) < 0.05, "saved _paused_pos untouched by blocked cue")
	_check(dir.resume_voice(0.0), "manual resume_voice succeeds")
	_check(not dir.is_paused() and dir.is_playing_voice(), "resumed playing after manual pause")

	# Cue interrupting narration -> distance pause saves underlying narration position.
	var narr_pos: float = minf(4.0, dir.get_playback_duration_sec() * 0.5)
	dir.seek_voice(narr_pos)
	dir.reset_cooldowns()
	_check(dir.play_reactive_cue("rotate_inspect"), "cue interrupts active narration")
	_check(dir.get_active_channel() == "cue", "active channel switched to cue")
	_check(dir.pause_for_distance(), "pause_for_distance saves interrupted narration")
	_check(dir._paused_channel == "narration", "saved channel is underlying narration")
	_check(absf(dir._paused_pos - narr_pos) < 0.25, "saved pos matches pre-cue narration pos (got %.2f)" % dir._paused_pos)
	_check(dir.resume_from_distance(), "resuming restores narration cleanly")
	_check(dir.get_active_channel() == "narration", "active channel restored to narration")

	dir.stop_all()
	dir.queue_free()
	await process_frame


func _test_transport_seek_skip_and_channel_jump() -> void:
	var dir := AudioDirector.new()
	dir.auto_start_ambience = false
	root.add_child(dir)
	await process_frame

	var ch05: ChapterData = SceneCatalog.get_chapter(4)
	dir.play_chapter_sequence(ch05)
	_check(dir.has_channel("shloka"), "Ch05 has shloka channel")
	_check(dir.has_channel("narration"), "Ch05 has narration channel")
	_check(not dir.jump_to_channel("unknown"), "unknown channel rejected")

	_check(dir.jump_to_channel("narration"), "jump_to_channel('narration') works on Ch05")
	_check(dir.get_active_channel() == "narration", "active channel is 'narration'")
	var dur: float = dir.get_playback_duration_sec()
	_check(dur > 5.0, "Ch05 narration duration > 5s (got %.2f)" % dur)

	_check(dir.seek_voice(-10.0) == 0.0, "seek_voice clamps negative to 0.0")
	_check(is_equal_approx(dir.seek_voice(9999.0), dur), "seek_voice clamps > duration to dur")
	var ratio_end: float = dir.get_progress_ratio()
	_check(is_equal_approx(ratio_end, 1.0), "progress ratio clamps to 1.0 (got %.5f)" % ratio_end)
	_check(dir.seek_voice(2.0) == 2.0, "seek_voice(2.0) exact")
	var skip_fwd: float = dir.skip_voice(5.0)
	_check(is_equal_approx(skip_fwd, minf(7.0, dur)), "skip_voice(+5) works (got %.4f vs %.4f)" % [skip_fwd, minf(7.0, dur)])
	var skip_back: float = dir.skip_voice(-5.0)
	_check(is_equal_approx(skip_back, 2.0), "skip_voice(-5) works (got %.4f)" % skip_back)
	_check(dir.skip_voice(-99.0) == 0.0, "skip_voice underflow clamps to 0.0")

	_check(not dir.toggle_play_pause(), "toggle_play_pause pauses playing clip")
	_check(dir.is_paused(), "paused via toggle")
	_check(is_equal_approx(dir.seek_voice(4.5), 4.5), "seek while paused updates _paused_pos")
	_check(is_equal_approx(dir._paused_pos, 4.5), "_paused_pos updated to 4.5")
	_check(dir.toggle_play_pause(), "toggle_play_pause resumes clip")
	_check(not dir.is_paused() and absf(dir.get_playback_position_sec() - 4.5) < 0.25, "toggle resume starts at sought pos")

	_check(dir.jump_to_channel("shloka"), "jump_to_channel('shloka') jumps back to shloka")
	_check(dir.get_active_channel() == "shloka", "active channel is 'shloka'")

	# Chapter without shloka rejects shloka jump safely without interrupting narration.
	var ch01: ChapterData = SceneCatalog.get_chapter(0)
	dir.play_chapter_sequence(ch01)
	_check(not dir.has_channel("shloka") and dir.has_channel("narration"), "Ch01 only has narration channel")
	_check(not dir.jump_to_channel("shloka"), "jump_to_channel('shloka') returns false on Ch01")
	_check(dir.get_active_channel() == "narration" and dir.is_playing_voice(), "Ch01 narration stays playing after rejected jump")

	dir.stop_all()
	dir.queue_free()
	await process_frame


func _test_transcript_segments_verbatim() -> void:
	var dir := AudioDirector.new()
	dir.auto_start_ambience = false
	root.add_child(dir)
	await process_frame

	# Verbatim Devanagari + avagraha on Ch08 Tamra.
	var ch08: ChapterData = SceneCatalog.get_chapter(7)
	dir.play_chapter_sequence(ch08)
	var shloka_segs: Array[Dictionary] = dir.get_active_transcript_segments()
	_check(not shloka_segs.is_empty(), "Ch08 shloka produces transcript segments")
	var joined_shloka: String = ""
	for s: Dictionary in shloka_segs:
		joined_shloka += str(s["text"]) + " "
	_check(joined_shloka.contains("चतुर्थी ताम्रा नामS"), "Shloka segments preserve verbatim 'चतुर्थी ताम्रा नामS'")
	_check(is_equal_approx(float(shloka_segs[0]["start_sec"]), 0.0), "First segment starts at 0.0")
	_check(is_equal_approx(float(shloka_segs[shloka_segs.size() - 1]["end_sec"]), dir.get_playback_duration_sec()), "Last segment ends at exact duration")

	# Verbatim PDF English wording on Ch07 Shweta.
	var ch07: ChapterData = SceneCatalog.get_chapter(6)
	dir.play_chapter_sequence(ch07)
	dir.jump_to_channel("narration")
	var narr_segs: Array[Dictionary] = dir.get_active_transcript_segments()
	_check(narr_segs.size() >= 2, "Ch07 narration splits into >= 2 sentence segments (got %d)" % narr_segs.size())
	var joined_narr: String = ""
	var prev_end: float = 0.0
	var monotonic_ok: bool = true
	for s: Dictionary in narr_segs:
		joined_narr += str(s["text"]) + " "
		if float(s["start_sec"]) < prev_end - 0.001 or float(s["end_sec"]) < float(s["start_sec"]) - 0.001:
			monotonic_ok = false
		prev_end = float(s["end_sec"])
	_check(monotonic_ok, "Transcript segment timestamps contiguous & monotonic")
	_check(joined_narr.contains("one-twelveth") and joined_narr.contains("Mashak"), "Narration segments preserve verbatim 'one-twelveth' & 'Mashak'")

	dir.seek_voice(0.0)
	_check(dir.get_active_segment_index() == 0, "Segment index 0 at start")
	dir.seek_voice(dir.get_playback_duration_sec())
	_check(dir.get_active_segment_index() == narr_segs.size() - 1, "Segment index last at end")

	dir.stop_all()
	dir.queue_free()
	await process_frame


func _test_main_scene_distance_wiring() -> void:
	var packed := load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate() as MainScene
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = TEST_PROGRESS_PATH
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var dir: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var body: FloatingBody = main.floating_body
	var skin: SkinLayerBlock = main.skin_layer_block

	var cues_seen: Array[String] = []
	audio.cue_played.connect(func(ev: String, _txt: String) -> void: cues_seen.append(ev))

	# Ch01 FloatingBody expanded-distance narration pause/resume wiring.
	_check(absf(body.narration_enter_radius - 3.55) < 0.001, "FloatingBody narration_enter_radius == 3.55")
	_check(absf(body.narration_exit_radius - 4.35) < 0.001, "FloatingBody narration_exit_radius == 4.35")
	var p1: float = minf(2.0, audio.get_playback_duration_sec() * 0.4)
	audio.seek_voice(p1)
	body.leaving_near.emit()
	await process_frame
	_check(not audio.is_paused_by_distance(), "Ch01 FloatingBody.leaving_near (body descent at 3.35m) does not prematurely pause narration")
	body.narration_exited.emit()
	await process_frame
	_check(audio.is_paused_by_distance(), "Ch01 FloatingBody.narration_exited (>4.35m) pauses audio")
	body.narration_entered.emit()
	await process_frame
	_check(not audio.is_paused_by_distance(), "Ch01 FloatingBody.narration_entered (<=3.55m) resumes audio")
	_check(absf(audio.get_playback_position_sec() - p1) < 0.3, "Ch01 resumes near saved pos")

	# Ch05 SkinLayerBlock leave_near / enter_near wiring.
	dir.select_chapter(4)
	await process_frame
	var p5: float = minf(2.4, audio.get_playback_duration_sec() * 0.4)
	audio.seek_voice(p5)
	skin.interaction_event.emit("leave_near", {})
	await process_frame
	_check(audio.is_paused_by_distance(), "Ch05 SkinLayerBlock leave_near pauses audio")
	skin.interaction_event.emit("enter_near", {})
	await process_frame
	_check(not audio.is_paused_by_distance(), "Ch05 SkinLayerBlock enter_near resumes audio")
	_check(absf(audio.get_playback_position_sec() - p5) < 0.3, "Ch05 resumes near saved pos")
	_check(not ("step_back" in cues_seen) and not ("leave_near" in cues_seen), "MainScene emits 0 step_back voice cues")
	_check(not ("approach_body" in cues_seen), "MainScene does not speak approach_body during resume")

	audio.set_ambience_enabled(false)
	audio.stop_all()
	main.queue_free()
	await process_frame
	await process_frame
