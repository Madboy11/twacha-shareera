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
	_test_bus_layout()
	_test_manifest_and_audio_streams()
	await _test_audio_director_behavior()
	print("TASK-7 AUDIO TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)


func _test_bus_layout() -> void:
	var layout_path: String = str(ProjectSettings.get_setting("audio/buses/default_bus_layout", ""))
	_check(layout_path == "res://default_bus_layout.tres", "project.godot references default_bus_layout.tres (got '%s')" % layout_path)

	for bus_name: String in ["Master", "Ambience", "SFX", "Voice"]:
		var idx: int = AudioServer.get_bus_index(bus_name)
		_check(idx >= 0, "Audio bus '%s' exists (idx=%d)" % [bus_name, idx])

	var amb_idx: int = AudioServer.get_bus_index("Ambience")
	if amb_idx >= 0:
		_check(AudioServer.get_bus_send(amb_idx) == &"Master", "Ambience sends to Master")
		_check(AudioServer.get_bus_effect_count(amb_idx) >= 1, "Ambience has ducking compressor")
		if AudioServer.get_bus_effect_count(amb_idx) >= 1:
			var fx: AudioEffect = AudioServer.get_bus_effect(amb_idx, 0)
			_check(fx is AudioEffectCompressor, "Ambience effect 0 is AudioEffectCompressor")
			if fx is AudioEffectCompressor:
				_check((fx as AudioEffectCompressor).sidechain == &"Voice", "Ambience compressor sidechains Voice")

	var master_idx: int = AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		_check(AudioServer.get_bus_effect_count(master_idx) >= 1, "Master has safety limiter")
		if AudioServer.get_bus_effect_count(master_idx) >= 1:
			_check(AudioServer.get_bus_effect(master_idx, 0) is AudioEffectHardLimiter, "Master effect 0 is AudioEffectHardLimiter")


func _test_manifest_and_audio_streams() -> void:
	var manifest_text: String = FileAccess.get_file_as_string("res://data/audio_manifest.json")
	_check(not manifest_text.is_empty(), "data/audio_manifest.json readable")
	var parsed: Variant = JSON.parse_string(manifest_text)
	_check(parsed is Dictionary, "audio_manifest.json parses as Dictionary")
	if not (parsed is Dictionary):
		return
	var manifest: Dictionary = parsed as Dictionary

	var shlokas: Array = manifest.get("shlokas", []) as Array
	var narrations: Array = manifest.get("narration", []) as Array
	var cues: Array = manifest.get("cues", []) as Array
	var sfx: Array = manifest.get("sfx", []) as Array
	var ambience: Array = manifest.get("ambience", []) as Array

	_check(shlokas.size() == 9, "Manifest lists 9 shloka clips (got %d)" % shlokas.size())
	_check(narrations.size() == 12, "Manifest lists 12 narration clips (got %d)" % narrations.size())
	_check(cues.size() == 8, "Manifest lists 8 reactive cue clips (got %d)" % cues.size())
	_check(sfx.size() == 3, "Manifest lists 3 UI SFX clips (got %d)" % sfx.size())
	_check(ambience.size() == 1, "Manifest lists 1 ambience bed (got %d)" % ambience.size())

	var expected_shloka_nums: Array[int] = [2, 3, 5, 6, 7, 8, 9, 10, 11]
	var seen_shloka_nums: Array[int] = []

	for group_name: String in ["shlokas", "narration", "cues", "sfx", "ambience"]:
		var entries: Array = manifest.get(group_name, []) as Array
		for raw: Variant in entries:
			var entry: Dictionary = raw as Dictionary
			var res_path: String = str(entry.get("res_path", ""))
			var stream: AudioStream = AudioDirector.load_audio_stream(res_path)
			_check(stream != null, "%s loads as AudioStream: %s" % [group_name, res_path])
			if stream != null:
				_check(stream.get_length() > 0.03, "%s has positive length: %s (%.3fs)" % [group_name, res_path, stream.get_length()])
			if group_name == "shlokas":
				seen_shloka_nums.append(int(entry.get("number", 0)))
				_check(bool(entry.get("replaceable", false)), "Shloka entry marked replaceable: %s" % res_path)
			if group_name in ["shlokas", "narration", "cues"]:
				var lufs: float = float(entry.get("integrated_lufs", 0.0))
				var tp: float = float(entry.get("true_peak_dbtp", 0.0))
				_check(absf(lufs - (-14.0)) <= 0.6, "%s LUFS near -14.0 (got %.2f)" % [res_path, lufs])
				_check(tp <= -1.0, "%s true peak <= -1.0 dBTP (got %.2f)" % [res_path, tp])

	seen_shloka_nums.sort()
	_check(seen_shloka_nums == expected_shloka_nums, "Shloka scene numbers exact match %s" % str(expected_shloka_nums))

	# Cross-check every ChapterData .tres path resolves to a real AudioStream
	var chapters: Array[ChapterData] = SceneCatalog.get_all_chapters()
	_check(chapters.size() == 12, "SceneCatalog returns 12 chapters")
	for ch: ChapterData in chapters:
		_check(AudioDirector.load_audio_stream(ch.narration_audio_path) != null, "%s narration_audio_path loads" % ch.id)
		if ch.has_shloka():
			_check(AudioDirector.load_audio_stream(ch.shloka_audio_path) != null, "%s shloka_audio_path loads" % ch.id)
		else:
			_check(ch.shloka_audio_path.is_empty(), "%s (no shloka) has empty shloka_audio_path" % ch.id)


func _test_audio_director_behavior() -> void:
	var director := AudioDirector.new()
	director.cue_cooldown_sec = 3.2
	director.global_cue_gap_sec = 0.2
	director.auto_start_ambience = false
	root.add_child(director)
	await process_frame

	var subtitles: Array[String] = []
	var cues_seen: Array[String] = []
	var seq_done: Array[String] = []
	director.subtitle_changed.connect(func(speaker: String, text: String) -> void:
		subtitles.append("%s:%s" % [speaker, text.left(24)])
	)
	director.cue_played.connect(func(event_id: String, _text: String) -> void:
		cues_seen.append(event_id)
	)
	director.chapter_sequence_finished.connect(func(cid: String) -> void:
		seq_done.append(cid)
	)

	# Cooldown blocks rapid double-fire & canonical alias shares cooldown
	_check(director.play_reactive_cue("approach_body"), "First approach_body cue fires")
	_check(not director.play_reactive_cue("approach_body"), "Immediate duplicate approach_body blocked by cooldown")
	_check(not director.play_reactive_cue("enter_near"), "Alias enter_near shares cooldown bucket")
	_check(cues_seen.size() == 1, "Only 1 cue_played emitted during double-fire")

	# Reset cooldowns + interrupt allows immediate next cue
	director.reset_cooldowns()
	_check(director.play_reactive_cue("layer_exploded", "", false, true), "layer_exploded fires after reset")
	_check(director.is_playing_voice(), "Voice/cue player reports playing")
	_check(director.get_active_channel() == "cue", "Active channel is 'cue'")

	# Shloka protection: play Ch08 (Tamra, has shloka) and ensure reactive cue doesn't abort shloka
	var tamra: ChapterData = SceneCatalog.get_chapter(7)
	director.reset_cooldowns()
	director.play_chapter_sequence(tamra)
	_check(director.get_active_channel() == "shloka", "Ch08 starts on 'shloka' channel")
	_check(not director.play_reactive_cue("rotate_inspect"), "Reactive cue does not interrupt active shloka")
	_check(director.get_active_channel() == "shloka", "Shloka channel stays intact")

	# Replay & Stop
	director.replay_current()
	_check(director.get_active_channel() == "shloka", "replay_current restarts Ch08 shloka")
	director.stop_all()
	_check(not director.is_playing_voice(), "stop_all halts playback")
	_check(director.get_active_channel().is_empty(), "stop_all clears active channel")

	# Mute & bus volume-at-zero safety (no -inf dB)
	director.set_muted(true)
	_check(director.is_muted(), "is_muted() returns true")
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "Master bus muted")
	director.set_muted(false)
	_check(not director.is_muted(), "is_muted() returns false after unmute")
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "Master bus unmuted")

	director.set_bus_volume(&"Ambience", 0.0)
	_check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "Ambience muted at slider 0.0")
	director.set_bus_volume(&"Ambience", 0.5)
	_check(not AudioServer.is_bus_mute(AudioServer.get_bus_index("Ambience")), "Ambience unmuted at slider 0.5")
	_check(is_finite(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Ambience"))), "Ambience volume dB is finite")

	# SFX & Ambience loading
	_check(director.play_sfx("hover"), "hover SFX plays")
	_check(director.play_sfx("select"), "select SFX plays")
	_check(director.play_sfx("slide"), "slide SFX plays")
	_check(not director.play_sfx("nonexistent_sfx"), "Unknown SFX fails gracefully")
	director.set_ambience_enabled(true)
	_check(director.is_ambience_enabled(), "Ambience enabled cleanly")
	director.set_ambience_enabled(false)

	# Missing optional clips fail gracefully without error
	var dummy_ch := ChapterData.new()
	dummy_ch.id = "ch99_dummy"
	dummy_ch.shloka_audio_path = "res://assests/audio/shlokas/does_not_exist.ogg"
	dummy_ch.narration_audio_path = "res://assests/audio/narration/does_not_exist.ogg"
	dummy_ch.narration_text = "Fallback subtitle check."
	director.play_chapter_sequence(dummy_ch)
	_check("ch99_dummy" in seq_done, "Missing optional chapter audio completes gracefully")
	_check(not director.is_playing_voice(), "Missing optional chapter leaves player idle")

	director.stop_all()
	director.queue_free()
	await process_frame
	await process_frame
