class_name AudioDirector
extends Node

signal subtitle_changed(speaker: String, text: String)
signal cue_played(event_id: String, text: String)
signal chapter_sequence_finished(chapter_id: String)
signal playback_state_changed(is_playing: bool, channel: String)
signal mute_changed(muted: bool)
signal transport_updated(channel: String, pos_sec: float, dur_sec: float, is_playing: bool, is_paused: bool)
signal distance_pause_changed(paused: bool)

const BUS_MASTER: StringName = &"Master"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const BUS_VOICE: StringName = &"Voice"

const AMBIENCE_PATH: String = "res://assests/audio/ambience/lab_ambience.ogg"
const CUE_BASE_DIR: String = "res://assests/audio/cues/"

const DISTANCE_FADE_OUT_SEC: float = 0.18
const DISTANCE_FADE_IN_SEC: float = 0.16
const MANUAL_FADE_OUT_SEC: float = 0.12
const MANUAL_FADE_IN_SEC: float = 0.12
const TRANSPORT_EMIT_INTERVAL_SEC: float = 0.10
const MIN_AUDIBLE_GAIN: float = 0.0001
const SILENT_DB: float = -80.0

const CANONICAL_CUE_MAP: Dictionary = {
	"approach_body": "approach_body",
	"enter_near": "approach_body",
	"step_back": "step_back",
	"leave_near": "step_back",
	"layer_exploded": "layer_exploded",
	"explode_open": "layer_exploded",
	"layer_assembled": "layer_assembled",
	"explode_close": "layer_assembled",
	"forceps_peel": "forceps_peel",
	"layer_isolated": "forceps_peel",
	"vrihi_sliced": "vrihi_sliced",
	"rotate_inspect": "rotate_inspect",
	"photo_zoomed": "photo_zoomed",
}

const CUE_FILE_MAP: Dictionary = {
	"approach_body": "approach_body.ogg",
	"step_back": "step_back.ogg",
	"layer_exploded": "layer_exploded.ogg",
	"layer_assembled": "layer_assembled.ogg",
	"forceps_peel": "forceps_peel.ogg",
	"vrihi_sliced": "vrihi_sliced.ogg",
	"rotate_inspect": "rotate_inspect.ogg",
	"photo_zoomed": "photo_zoomed.ogg",
}

const SFX_FILE_MAP: Dictionary = {
	"hover": "sfx_hover_tick.ogg",
	"hover_tick": "sfx_hover_tick.ogg",
	"select": "sfx_select_chime.ogg",
	"select_chime": "sfx_select_chime.ogg",
	"slide": "sfx_layer_slide.ogg",
	"layer_slide": "sfx_layer_slide.ogg",
}

const DEFAULT_CUE_TEXTS: Dictionary = {
	"approach_body": "Moving closer into study scale. Inspect the skin layer structure and clinical cards around you.",
	"step_back": "Stepping back to overview scale. Return closer whenever you want to inspect finer details.",
	"layer_exploded": "Skin layers separated outward, from Avabhasini on the surface down to Mamsadhara at the base.",
	"layer_assembled": "All seven skin layers are now assembled together into one anatomical block.",
	"forceps_peel": "Surgical forceps lifting the highlighted layer so you can examine its thickness and underlying structure.",
	"vrihi_sliced": "Vrihi grain divided into equal parts. Observe the glowing section representing this layer's classical thickness.",
	"rotate_inspect": "Rotating the anatomical model so you can inspect the skin layers from another angle.",
	"photo_zoomed": "Enlarging the clinical reference photograph. Select it again or close it to return to the gallery.",
}

@export_range(0.0, 30.0, 0.1) var cue_cooldown_sec: float = 3.5
@export_range(0.0, 10.0, 0.1) var global_cue_gap_sec: float = 0.8
@export var auto_start_ambience: bool = false
@export var resume_narration_after_cue: bool = true

var _voice_player: AudioStreamPlayer = null
var _cue_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _ambience_player: AudioStreamPlayer = null

var _sfx_cache: Dictionary = {}
var _current_chapter: ChapterData = null
var _pending_narration_stream: AudioStream = null
var _pending_narration_text: String = ""
var _active_channel: String = ""
var _active_narration_text: String = ""
var _active_text: String = ""
var _last_channel: String = ""

var _resume_stream: AudioStream = null
var _resume_pos: float = 0.0
var _resume_text: String = ""
var _resume_chapter_id: String = ""

# Distance & manual pause state (exact saved fields for TASK-15/16).
var _paused: bool = false
var _paused_by_distance: bool = false
var _paused_chapter_id: String = ""
var _paused_channel: String = ""
var _paused_stream: AudioStream = null
var _paused_pos: float = 0.0
var _paused_text: String = ""
var _distance_state: String = "normal"
var _approach_spoken_once: bool = false
var _paused_far_hint_shown: bool = false

# Smooth linear volume fade state (never modifies AudioServer bus volumes).
var _voice_gain: float = 1.0
var _fade_active: bool = false
var _fade_start_gain: float = 1.0
var _fade_target_gain: float = 1.0
var _fade_elapsed: float = 0.0
var _fade_duration: float = 0.0
var _fade_stop_on_done: bool = false
var _cue_fade_active: bool = false
var _cue_gain: float = 1.0
var _cue_fade_elapsed: float = 0.0
var _cue_fade_duration: float = 0.0

var _transport_emit_accum: float = 0.0
var _last_known_pos: float = 0.0
var _seek_guard_frames: int = 0
var _cached_segments_key: String = ""
var _cached_segments: Array[Dictionary] = []

var _sequence_gen: int = 0
var _cue_gen: int = 0
var _suppress_voice_finish: bool = false
var _suppress_cue_finish: bool = false

var _event_last_msec: Dictionary = {}
var _last_global_cue_msec: int = -100000
var _muted: bool = false
var _ambience_enabled: bool = false
var _players_ready: bool = false
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	_ensure_players()
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		_muted = AudioServer.is_bus_mute(master_idx)
	if auto_start_ambience:
		set_ambience_enabled(true)


func _process(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if _seek_guard_frames > 0:
		_seek_guard_frames -= 1

	if _fade_active:
		_fade_elapsed += dt
		var u: float = clampf(_fade_elapsed / maxf(_fade_duration, 0.0001), 0.0, 1.0)
		_voice_gain = lerpf(_fade_start_gain, _fade_target_gain, u)
		_apply_player_gain(_voice_player, _voice_gain)
		if u >= 1.0:
			_fade_active = false
			if _fade_stop_on_done:
				_fade_stop_on_done = false
				_suppress_voice_finish = true
				_voice_player.stop()
				_suppress_voice_finish = false
				_voice_gain = 1.0
				_apply_player_gain(_voice_player, 1.0)

	if _cue_fade_active:
		_cue_fade_elapsed += dt
		var cu: float = clampf(_cue_fade_elapsed / maxf(_cue_fade_duration, 0.0001), 0.0, 1.0)
		_cue_gain = lerpf(1.0, 0.0, cu)
		_apply_player_gain(_cue_player, _cue_gain)
		if cu >= 1.0:
			_cue_fade_active = false
			_suppress_cue_finish = true
			_cue_player.stop()
			_suppress_cue_finish = false
			_cue_gain = 1.0
			_apply_player_gain(_cue_player, 1.0)

	if not _paused and is_playing_voice():
		_transport_emit_accum += dt
		if _transport_emit_accum >= TRANSPORT_EMIT_INTERVAL_SEC:
			_transport_emit_accum = 0.0
			_emit_transport_updated()
	else:
		_transport_emit_accum = 0.0


func _ensure_players() -> void:
	if _players_ready:
		return
	_players_ready = true

	_voice_player = AudioStreamPlayer.new()
	_voice_player.name = "VoicePlayer"
	_voice_player.bus = BUS_VOICE
	_voice_player.finished.connect(_on_voice_finished)
	add_child(_voice_player)

	_cue_player = AudioStreamPlayer.new()
	_cue_player.name = "CuePlayer"
	_cue_player.bus = BUS_VOICE
	_cue_player.finished.connect(_on_cue_finished)
	add_child(_cue_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "SfxPlayer"
	_sfx_player.bus = BUS_SFX
	_sfx_player.max_polyphony = 4
	add_child(_sfx_player)

	_ambience_player = AudioStreamPlayer.new()
	_ambience_player.name = "AmbiencePlayer"
	_ambience_player.bus = BUS_AMBIENCE
	add_child(_ambience_player)


func play_chapter_sequence(chapter: ChapterData) -> void:
	_ensure_players()
	_stop_voice_and_cue_internal(false)
	_current_chapter = chapter
	_paused_far_hint_shown = false
	_last_channel = ""
	_cached_segments_key = ""
	_cached_segments.clear()
	_sequence_gen += 1
	var gen: int = _sequence_gen

	if chapter == null:
		subtitle_changed.emit("", "")
		playback_state_changed.emit(false, "")
		_emit_transport_updated()
		return

	var shloka_stream: AudioStream = null
	if not chapter.shloka_audio_path.strip_edges().is_empty():
		shloka_stream = load_audio_stream(chapter.shloka_audio_path)

	var narration_stream: AudioStream = null
	if not chapter.narration_audio_path.strip_edges().is_empty():
		narration_stream = load_audio_stream(chapter.narration_audio_path)

	if shloka_stream != null:
		_pending_narration_stream = narration_stream
		_pending_narration_text = chapter.narration_text
		_active_channel = "shloka"
		_last_channel = "shloka"
		_active_narration_text = ""
		_active_text = chapter.shloka_text
		_last_known_pos = 0.0
		_seek_guard_frames = 2
		_reset_voice_gain()
		_voice_player.stream = shloka_stream
		_voice_player.play(0.0)
		subtitle_changed.emit("Shloka", chapter.shloka_text)
		playback_state_changed.emit(true, "shloka")
		_emit_transport_updated()
		return

	if narration_stream != null:
		_start_narration(narration_stream, chapter.narration_text)
		return

	# Graceful fallback when optional audio files are absent.
	_active_channel = ""
	_active_text = ""
	if not chapter.narration_text.strip_edges().is_empty():
		subtitle_changed.emit("Narration", chapter.narration_text)
	elif not chapter.shloka_text.strip_edges().is_empty():
		subtitle_changed.emit("Shloka", chapter.shloka_text)
	playback_state_changed.emit(false, "")
	_emit_transport_updated()
	if gen == _sequence_gen:
		chapter_sequence_finished.emit(chapter.id)


func play_reactive_cue(
	event_id: String,
	text: String = "",
	ignore_cooldown: bool = false,
	interrupt_voice: bool = false
) -> bool:
	_ensure_players()
	var clean_id: String = event_id.strip_edges()
	if clean_id.is_empty():
		return false

	var canonical_id: String = str(CANONICAL_CUE_MAP.get(clean_id, clean_id))

	# Never play repeating step_back / leave_near voice prompts.
	if canonical_id == "step_back":
		return false

	# Never play approach_body over a distance-paused clip, and speak it at most once per session.
	if canonical_id == "approach_body":
		if _paused_by_distance or _paused:
			return false
		if _approach_spoken_once:
			return false

	# Never let non-interrupting cues overwrite a saved paused position.
	if _paused and not interrupt_voice:
		return false

	var now_msec: int = Time.get_ticks_msec()
	var per_event_ms: int = int(maxf(cue_cooldown_sec, 0.0) * 1000.0)
	var global_gap_ms: int = int(maxf(global_cue_gap_sec, 0.0) * 1000.0)

	if not ignore_cooldown:
		if _event_last_msec.has(canonical_id):
			if now_msec - int(_event_last_msec[canonical_id]) < per_event_ms:
				return false
		if now_msec - _last_global_cue_msec < global_gap_ms:
			return false

	var display_text: String = text.strip_edges()
	if display_text.is_empty() and _current_chapter != null:
		display_text = _current_chapter.get_cue_text(clean_id).strip_edges()
		if display_text.is_empty():
			display_text = _current_chapter.get_cue_text(canonical_id).strip_edges()
	if display_text.is_empty():
		display_text = str(DEFAULT_CUE_TEXTS.get(canonical_id, ""))

	var cue_path: String = resolve_cue_audio_path(clean_id)
	var cue_stream: AudioStream = load_audio_stream(cue_path) if not cue_path.is_empty() else null

	# Protect active Sanskrit shloka chants from accidental interruption.
	if _active_channel == "shloka" and _voice_player.playing and not interrupt_voice:
		_event_last_msec[canonical_id] = now_msec
		_last_global_cue_msec = now_msec
		if not display_text.is_empty():
			subtitle_changed.emit("Guide", display_text)
		_play_subtle_cue_sfx(canonical_id)
		return false

	if _active_channel == "narration" and _voice_player.playing and not interrupt_voice:
		if resume_narration_after_cue and cue_stream != null and _current_chapter != null:
			_resume_stream = _voice_player.stream
			_resume_pos = get_playback_position_sec()
			_resume_text = _active_narration_text
			_resume_chapter_id = _current_chapter.id
			_suppress_voice_finish = true
			_voice_player.stop()
			_suppress_voice_finish = false
		else:
			_event_last_msec[canonical_id] = now_msec
			_last_global_cue_msec = now_msec
			if not display_text.is_empty():
				subtitle_changed.emit("Guide", display_text)
			_play_subtle_cue_sfx(canonical_id)
			return false
	elif interrupt_voice:
		_clear_pause_state(true)
		_clear_resume_state()
		_pending_narration_stream = null
		_pending_narration_text = ""
		_reset_voice_gain()
		_suppress_voice_finish = true
		_voice_player.stop()
		_suppress_voice_finish = false
		_cue_fade_active = false
		_cue_gain = 1.0
		_apply_player_gain(_cue_player, 1.0)
		_suppress_cue_finish = true
		_cue_player.stop()
		_suppress_cue_finish = false

	_event_last_msec[canonical_id] = now_msec
	_last_global_cue_msec = now_msec
	if canonical_id == "approach_body":
		_approach_spoken_once = true
	_play_subtle_cue_sfx(canonical_id)

	if cue_stream != null:
		_cue_gen += 1
		_cue_fade_active = false
		_cue_gain = 1.0
		_apply_player_gain(_cue_player, 1.0)
		_active_channel = "cue"
		_active_text = display_text
		_last_known_pos = 0.0
		_seek_guard_frames = 2
		_cue_player.stream = cue_stream
		_cue_player.play(0.0)
		if not display_text.is_empty():
			subtitle_changed.emit("Guide", display_text)
		cue_played.emit(clean_id, display_text)
		playback_state_changed.emit(true, "cue")
		_emit_transport_updated()
		return true

	# Optional cue clip absent: still provide subtitle & event without error.
	if not display_text.is_empty():
		subtitle_changed.emit("Guide", display_text)
	cue_played.emit(clean_id, display_text)
	return true


func play_sfx(sfx_id: String, pitch_jitter: float = 0.04) -> bool:
	_ensure_players()
	var fname: String = str(SFX_FILE_MAP.get(sfx_id.strip_edges(), ""))
	if fname.is_empty():
		return false

	var stream: AudioStream = null
	if _sfx_cache.has(fname):
		stream = _sfx_cache[fname] as AudioStream
	else:
		stream = load_audio_stream(CUE_BASE_DIR + fname)
		if stream != null:
			_sfx_cache[fname] = stream

	if stream == null:
		return false

	var clamped_jitter: float = clampf(pitch_jitter, 0.0, 0.25)
	_sfx_player.pitch_scale = 1.0 + _rng.randf_range(-clamped_jitter, clamped_jitter)
	_sfx_player.stream = stream
	_sfx_player.play()
	return true


func replay_current() -> void:
	if _current_chapter == null:
		return
	play_chapter_sequence(_current_chapter)


func stop_all() -> void:
	_ensure_players()
	_stop_voice_and_cue_internal(true)
	_sfx_player.stop()
	subtitle_changed.emit("", "")
	playback_state_changed.emit(false, "")
	_emit_transport_updated()


func pause_for_distance() -> bool:
	_ensure_players()
	if _paused:
		return false
	return _pause_internal(DISTANCE_FADE_OUT_SEC, true)


func resume_from_distance() -> bool:
	_ensure_players()
	if not _paused or not _paused_by_distance:
		return false
	return _resume_internal(DISTANCE_FADE_IN_SEC)


func pause_voice(fade_sec: float = MANUAL_FADE_OUT_SEC) -> bool:
	_ensure_players()
	if _paused:
		return false
	return _pause_internal(maxf(fade_sec, 0.0), false)


func resume_voice(fade_sec: float = MANUAL_FADE_IN_SEC) -> bool:
	_ensure_players()
	if not _paused:
		return false
	return _resume_internal(maxf(fade_sec, 0.0))


func toggle_play_pause() -> bool:
	_ensure_players()
	if _paused:
		resume_voice(MANUAL_FADE_IN_SEC)
		return is_playing_voice()
	if is_playing_voice():
		pause_voice(MANUAL_FADE_OUT_SEC)
		return false
	if _current_chapter != null:
		play_chapter_sequence(_current_chapter)
		return is_playing_voice()
	return false


func seek_voice(sec: float) -> float:
	_ensure_players()
	if not _paused and not is_playing_voice() and _current_chapter != null:
		var fallback_ch: String = _last_channel if _last_channel in ["shloka", "narration"] else ""
		if fallback_ch.is_empty():
			if has_channel("narration"):
				fallback_ch = "narration"
			elif has_channel("shloka"):
				fallback_ch = "shloka"
		if not fallback_ch.is_empty():
			jump_to_channel(fallback_ch)

	var dur: float = get_playback_duration_sec()
	if dur <= 0.0:
		return 0.0
	var target: float = clampf(sec, 0.0, dur)
	var play_pos: float = minf(target, maxf(dur - 0.02, 0.0))

	if _paused:
		_paused_pos = target
		_last_known_pos = target
		_emit_transport_updated()
		return target

	if _active_channel in ["shloka", "narration"] and _voice_player.stream != null:
		_last_known_pos = target
		_seek_guard_frames = 3
		if _fade_active and _fade_stop_on_done:
			_reset_voice_gain()
		_voice_player.play(play_pos)
		_emit_transport_updated()
		return target

	if _active_channel == "cue" and _cue_player.stream != null:
		_last_known_pos = target
		_seek_guard_frames = 3
		_cue_player.play(play_pos)
		_emit_transport_updated()
		return target

	return 0.0


func skip_voice(delta_sec: float) -> float:
	return seek_voice(get_playback_position_sec() + delta_sec)


func jump_to_channel(channel: String) -> bool:
	_ensure_players()
	if _current_chapter == null:
		return false
	var target_ch: String = channel.strip_edges().to_lower()
	if target_ch != "shloka" and target_ch != "narration":
		return false

	var target_stream: AudioStream = null
	if target_ch == "shloka":
		if _current_chapter.shloka_audio_path.strip_edges().is_empty():
			return false
		target_stream = load_audio_stream(_current_chapter.shloka_audio_path)
	else:
		if _current_chapter.narration_audio_path.strip_edges().is_empty():
			return false
		target_stream = load_audio_stream(_current_chapter.narration_audio_path)

	if target_stream == null:
		return false

	_clear_pause_state(true)
	_clear_resume_state()
	_cue_fade_active = false
	_cue_gain = 1.0
	_apply_player_gain(_cue_player, 1.0)
	_suppress_cue_finish = true
	_cue_player.stop()
	_suppress_cue_finish = false
	_reset_voice_gain()

	_last_known_pos = 0.0
	_seek_guard_frames = 2
	_cached_segments_key = ""
	_cached_segments.clear()

	if target_ch == "shloka":
		var narr_stream: AudioStream = null
		if not _current_chapter.narration_audio_path.strip_edges().is_empty():
			narr_stream = load_audio_stream(_current_chapter.narration_audio_path)
		_pending_narration_stream = narr_stream
		_pending_narration_text = _current_chapter.narration_text
		_active_channel = "shloka"
		_last_channel = "shloka"
		_active_narration_text = ""
		_active_text = _current_chapter.shloka_text
		_voice_player.stream = target_stream
		_voice_player.play(0.0)
		subtitle_changed.emit("Shloka", _current_chapter.shloka_text)
		playback_state_changed.emit(true, "shloka")
		_emit_transport_updated()
		return true

	_start_narration(target_stream, _current_chapter.narration_text)
	return true


func has_channel(channel: String) -> bool:
	if _current_chapter == null:
		return false
	var target_ch: String = channel.strip_edges().to_lower()
	if target_ch == "shloka":
		return not _current_chapter.shloka_audio_path.strip_edges().is_empty() and load_audio_stream(_current_chapter.shloka_audio_path) != null
	if target_ch == "narration":
		return not _current_chapter.narration_audio_path.strip_edges().is_empty() and load_audio_stream(_current_chapter.narration_audio_path) != null
	return false


func is_paused() -> bool:
	return _paused


func is_paused_by_distance() -> bool:
	return _paused_by_distance


func get_distance_state() -> String:
	return _distance_state


func get_voice_gain() -> float:
	return _voice_gain


func get_active_text() -> String:
	if _paused:
		return _paused_text
	return _active_text


func get_playback_position_sec() -> float:
	_ensure_players()
	var dur: float = get_playback_duration_sec()
	if _paused:
		return clampf(_paused_pos, 0.0, dur) if dur > 0.0 else maxf(_paused_pos, 0.0)
	var player: AudioStreamPlayer = _get_active_player()
	if player == null or not player.playing:
		return 0.0
	var raw_pos: float = player.get_playback_position()
	if _seek_guard_frames > 0:
		return clampf(_last_known_pos, 0.0, dur) if dur > 0.0 else maxf(_last_known_pos, 0.0)
	_last_known_pos = raw_pos
	return clampf(raw_pos, 0.0, dur) if dur > 0.0 else maxf(raw_pos, 0.0)


func get_playback_duration_sec() -> float:
	_ensure_players()
	if _paused:
		return _paused_stream.get_length() if _paused_stream != null else 0.0
	var player: AudioStreamPlayer = _get_active_player()
	if player != null and player.stream != null:
		return player.stream.get_length()
	return 0.0


func get_progress_ratio() -> float:
	var dur: float = get_playback_duration_sec()
	if dur <= 0.001:
		return 0.0
	return clampf(get_playback_position_sec() / dur, 0.0, 1.0)


func get_active_transcript_segments(override_text: String = "", override_duration: float = -1.0) -> Array[Dictionary]:
	var text: String = override_text if not override_text.is_empty() else get_active_text()
	var dur: float = override_duration if override_duration >= 0.0 else get_playback_duration_sec()
	var cache_key: String = "%s|%d|%s" % [_paused_channel if _paused else _active_channel, int(round(dur * 100.0)), text]
	if override_text.is_empty() and override_duration < 0.0 and cache_key == _cached_segments_key:
		return _cached_segments

	var segments: Array[Dictionary] = _build_transcript_segments(text, dur)
	if override_text.is_empty() and override_duration < 0.0:
		_cached_segments_key = cache_key
		_cached_segments = segments
	return segments


func get_active_segment_index() -> int:
	var segs: Array[Dictionary] = get_active_transcript_segments()
	if segs.is_empty():
		return -1
	var pos: float = get_playback_position_sec()
	for i: int in segs.size():
		var seg: Dictionary = segs[i]
		if pos >= float(seg["start_sec"]) and pos < float(seg["end_sec"]):
			return i
	return segs.size() - 1


func set_muted(muted: bool) -> void:
	_muted = muted
	var master_idx: int = AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, muted)
	mute_changed.emit(_muted)


func is_muted() -> bool:
	return _muted


func set_bus_volume(bus_name: StringName, slider_0_to_1: float) -> void:
	var idx: int = AudioServer.get_bus_index(bus_name)
	if idx == -1:
		return
	var clamped: float = clampf(slider_0_to_1, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, clamped <= 0.0)
	if clamped > 0.0:
		# Perceptual squared curve avoids bunching loudness near the bottom of the slider.
		AudioServer.set_bus_volume_linear(idx, clamped * clamped)


func set_ambience_enabled(enabled: bool) -> void:
	_ensure_players()
	_ambience_enabled = enabled
	if not enabled:
		_ambience_player.stop()
		return

	var stream: AudioStream = _ambience_player.stream
	if stream == null:
		stream = load_audio_stream(AMBIENCE_PATH)
		if stream == null:
			return
		if stream is AudioStreamOggVorbis:
			(stream as AudioStreamOggVorbis).loop = true
		_ambience_player.stream = stream

	if not _ambience_player.playing:
		_ambience_player.play()


func is_ambience_enabled() -> bool:
	return _ambience_enabled


func is_playing_voice() -> bool:
	_ensure_players()
	if _paused:
		return false
	return _voice_player.playing or _cue_player.playing


func get_active_channel() -> String:
	return _active_channel


func get_current_chapter() -> ChapterData:
	return _current_chapter


func reset_cooldowns() -> void:
	_event_last_msec.clear()
	_last_global_cue_msec = -100000


func resolve_cue_audio_path(event_id: String) -> String:
	var canonical_id: String = str(CANONICAL_CUE_MAP.get(event_id.strip_edges(), event_id.strip_edges()))
	var fname: String = str(CUE_FILE_MAP.get(canonical_id, ""))
	if fname.is_empty():
		return ""
	return CUE_BASE_DIR + fname


func connect_to_chapter_director(director: ChapterDirector) -> void:
	if director == null:
		return
	ChapterDirector.connect_listener_once(director.chapter_changed, _on_director_chapter_changed)
	ChapterDirector.connect_listener_once(director.explanation_requested, _on_director_explanation_requested)
	ChapterDirector.connect_listener_once(director.mute_changed, set_muted)


static func load_audio_stream(path: String) -> AudioStream:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return null

	var candidates: Array[String] = [clean_path]
	var ext: String = clean_path.get_extension().to_lower()
	if ext == "ogg":
		candidates.append(clean_path.get_basename() + ".wav")
	elif ext == "wav":
		candidates.append(clean_path.get_basename() + ".ogg")

	for cand: String in candidates:
		if ResourceLoader.exists(cand):
			var loaded: AudioStream = ResourceLoader.load(cand) as AudioStream
			if loaded != null:
				return loaded
		var abs_path: String = ProjectSettings.globalize_path(cand)
		if FileAccess.file_exists(abs_path):
			var cand_ext: String = cand.get_extension().to_lower()
			if cand_ext == "ogg":
				var ogg_stream: AudioStreamOggVorbis = AudioStreamOggVorbis.load_from_file(abs_path)
				if ogg_stream != null:
					return ogg_stream
			elif cand_ext == "wav":
				var wav_stream: AudioStreamWAV = AudioStreamWAV.load_from_file(abs_path)
				if wav_stream != null:
					return wav_stream

	return null


func _start_narration(stream: AudioStream, text: String) -> void:
	_pending_narration_stream = null
	_pending_narration_text = ""
	_active_channel = "narration"
	_last_channel = "narration"
	_active_narration_text = text
	_active_text = text
	_last_known_pos = 0.0
	_seek_guard_frames = 2
	_cached_segments_key = ""
	_cached_segments.clear()
	_reset_voice_gain()
	_voice_player.stream = stream
	_voice_player.play(0.0)
	subtitle_changed.emit("Narration", text)
	playback_state_changed.emit(true, "narration")
	_emit_transport_updated()


func _pause_internal(fade_sec: float, by_distance: bool) -> bool:
	var target_channel: String = ""
	var target_stream: AudioStream = null
	var target_pos: float = 0.0
	var target_text: String = ""

	if _active_channel in ["shloka", "narration"] and _voice_player.playing and _voice_player.stream != null:
		target_channel = _active_channel
		target_stream = _voice_player.stream
		target_pos = get_playback_position_sec()
		target_text = _active_text
	elif _active_channel == "cue" and _resume_stream != null and _current_chapter != null and _resume_chapter_id == _current_chapter.id:
		# Save underlying narration timestamp instead of losing it to the transient cue.
		target_channel = "narration"
		target_stream = _resume_stream
		target_pos = _resume_pos
		target_text = _resume_text
		_clear_resume_state()
		_start_cue_fade_out(fade_sec)
	elif _active_channel == "cue" and _cue_player.playing:
		# Standalone cue: fade out silently on walk-away without overwriting chapter pause state.
		if by_distance:
			_start_cue_fade_out(fade_sec)
		return false
	else:
		return false

	_paused = true
	_paused_by_distance = by_distance
	_paused_chapter_id = _current_chapter.id if _current_chapter != null else ""
	_paused_channel = target_channel
	_paused_stream = target_stream
	_paused_pos = clampf(target_pos, 0.0, maxf(target_stream.get_length(), 0.0))
	_paused_text = target_text
	_active_channel = target_channel
	_active_text = target_text
	_last_known_pos = _paused_pos
	_distance_state = "paused_far" if by_distance else "normal"

	if fade_sec > 0.001 and _voice_player.playing:
		_start_voice_fade(0.0, fade_sec, true)
	else:
		_fade_active = false
		_suppress_voice_finish = true
		_voice_player.stop()
		_suppress_voice_finish = false
		_voice_gain = 1.0
		_apply_player_gain(_voice_player, 1.0)

	if by_distance:
		distance_pause_changed.emit(true)
		if not _paused_far_hint_shown:
			_paused_far_hint_shown = true
			subtitle_changed.emit("Paused", "Paused — move closer to resume.")

	playback_state_changed.emit(false, _paused_channel)
	_emit_transport_updated()
	return true


func _resume_internal(fade_sec: float) -> bool:
	if _paused_stream == null:
		_clear_pause_state(true)
		return false
	if _current_chapter != null and not _paused_chapter_id.is_empty() and _paused_chapter_id != _current_chapter.id:
		_clear_pause_state(true)
		return false

	var was_distance_paused: bool = _paused_by_distance
	var stream: AudioStream = _paused_stream
	var ch: String = _paused_channel
	var pos: float = clampf(_paused_pos, 0.0, maxf(stream.get_length(), 0.0))
	var text: String = _paused_text
	var play_pos: float = minf(pos, maxf(stream.get_length() - 0.02, 0.0))

	_clear_pause_state(false)
	_active_channel = ch
	_last_channel = ch
	_active_text = text
	if ch == "narration":
		_active_narration_text = text
	_last_known_pos = pos
	_seek_guard_frames = 3

	var start_gain: float = _voice_gain if _fade_active else 0.0
	_fade_active = false
	_voice_gain = start_gain if fade_sec > 0.001 else 1.0
	_apply_player_gain(_voice_player, _voice_gain)

	_voice_player.stream = stream
	_voice_player.play(play_pos)
	if fade_sec > 0.001:
		_start_voice_fade(1.0, fade_sec, false)

	if was_distance_paused:
		distance_pause_changed.emit(false)

	var speaker: String = "Shloka" if ch == "shloka" else "Narration"
	subtitle_changed.emit(speaker, text)
	playback_state_changed.emit(true, ch)
	_emit_transport_updated()
	return true


func _start_voice_fade(target_gain: float, duration_sec: float, stop_on_done: bool) -> void:
	_fade_active = true
	_fade_start_gain = _voice_gain
	_fade_target_gain = clampf(target_gain, 0.0, 1.0)
	_fade_elapsed = 0.0
	_fade_duration = maxf(duration_sec, 0.001)
	_fade_stop_on_done = stop_on_done


func _start_cue_fade_out(duration_sec: float) -> void:
	if not _cue_player.playing:
		return
	if duration_sec <= 0.001:
		_cue_fade_active = false
		_cue_gain = 1.0
		_apply_player_gain(_cue_player, 1.0)
		_suppress_cue_finish = true
		_cue_player.stop()
		_suppress_cue_finish = false
		return
	_cue_fade_active = true
	_cue_gain = 1.0
	_cue_fade_elapsed = 0.0
	_cue_fade_duration = duration_sec


func _reset_voice_gain() -> void:
	_fade_active = false
	_fade_stop_on_done = false
	_voice_gain = 1.0
	_apply_player_gain(_voice_player, 1.0)


func _apply_player_gain(player: AudioStreamPlayer, linear_gain: float) -> void:
	if player == null:
		return
	var g: float = clampf(linear_gain, 0.0, 1.0)
	player.volume_db = SILENT_DB if g <= MIN_AUDIBLE_GAIN else linear_to_db(g)


func _get_active_player() -> AudioStreamPlayer:
	if _active_channel in ["shloka", "narration"]:
		return _voice_player
	if _active_channel == "cue":
		return _cue_player
	return null


func _emit_transport_updated() -> void:
	var ch: String = _paused_channel if _paused else _active_channel
	var pos: float = get_playback_position_sec()
	var dur: float = get_playback_duration_sec()
	transport_updated.emit(ch, pos, dur, is_playing_voice(), _paused)


func _stop_voice_and_cue_internal(emit_clear_gen: bool) -> void:
	if emit_clear_gen:
		_sequence_gen += 1
	_cue_gen += 1
	_pending_narration_stream = null
	_pending_narration_text = ""
	_active_narration_text = ""
	_active_text = ""
	_last_known_pos = 0.0
	_seek_guard_frames = 0
	_clear_pause_state(true)
	_clear_resume_state()
	_active_channel = ""
	_reset_voice_gain()

	_suppress_voice_finish = true
	_voice_player.stop()
	_suppress_voice_finish = false

	_cue_fade_active = false
	_cue_gain = 1.0
	_apply_player_gain(_cue_player, 1.0)
	_suppress_cue_finish = true
	_cue_player.stop()
	_suppress_cue_finish = false


func _clear_pause_state(emit_signal: bool) -> void:
	var was_distance_paused: bool = _paused_by_distance
	_paused = false
	_paused_by_distance = false
	_paused_chapter_id = ""
	_paused_channel = ""
	_paused_stream = null
	_paused_pos = 0.0
	_paused_text = ""
	_distance_state = "normal"
	if emit_signal and was_distance_paused:
		distance_pause_changed.emit(false)


func _clear_resume_state() -> void:
	_resume_stream = null
	_resume_pos = 0.0
	_resume_text = ""
	_resume_chapter_id = ""


func _build_transcript_segments(raw_text: String, total_duration: float) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var text: String = raw_text.strip_edges()
	if text.is_empty():
		return result

	var chunks: Array[Dictionary] = []
	var n: int = text.length()
	var seg_start: int = 0
	var i: int = 0
	while i < n:
		var ch: String = text[i]
		var split_after: int = -1
		if ch == "\n":
			split_after = i
		elif ch == "।" or ch == "॥":
			split_after = i + 1
			while split_after < n and (text[split_after] == "।" or text[split_after] == "॥"):
				split_after += 1
		elif ch == "." or ch == "?" or ch == "!":
			var next_i: int = i + 1
			if next_i >= n or text[next_i] == " " or text[next_i] == "\t" or text[next_i] == "\n":
				split_after = next_i

		if split_after >= 0:
			var slice_raw: String = text.substr(seg_start, split_after - seg_start)
			var trimmed: String = slice_raw.strip_edges()
			if not trimmed.is_empty():
				var lead_trim: int = slice_raw.find(trimmed)
				var c_start: int = seg_start + maxi(lead_trim, 0)
				chunks.append({
					"text": trimmed,
					"char_start": c_start,
					"char_end": c_start + trimmed.length(),
				})
			seg_start = split_after
			if ch == "\n":
				seg_start = i + 1
			i = seg_start
			continue
		i += 1

	if seg_start < n:
		var tail_raw: String = text.substr(seg_start)
		var tail_trim: String = tail_raw.strip_edges()
		if not tail_trim.is_empty():
			var lead_trim: int = tail_raw.find(tail_trim)
			var c_start: int = seg_start + maxi(lead_trim, 0)
			chunks.append({
				"text": tail_trim,
				"char_start": c_start,
				"char_end": c_start + tail_trim.length(),
			})

	var total_chars: float = 0.0
	for c: Dictionary in chunks:
		total_chars += maxf(float(str(c["text"]).length()), 1.0)
	if total_chars <= 0.0:
		total_chars = 1.0

	var dur: float = maxf(total_duration, 0.0)
	var cursor: float = 0.0
	for idx: int in chunks.size():
		var c: Dictionary = chunks[idx]
		var weight: float = maxf(float(str(c["text"]).length()), 1.0) / total_chars
		var seg_end: float = dur if (idx == chunks.size() - 1) else minf(dur, cursor + dur * weight)
		result.append({
			"index": idx,
			"text": str(c["text"]),
			"start_sec": cursor,
			"end_sec": seg_end,
			"char_start": int(c["char_start"]),
			"char_end": int(c["char_end"]),
		})
		cursor = seg_end

	return result


func _play_subtle_cue_sfx(canonical_id: String) -> void:
	match canonical_id:
		"layer_exploded", "layer_assembled", "forceps_peel":
			play_sfx("slide", 0.05)
		"photo_zoomed", "vrihi_sliced":
			play_sfx("select", 0.03)
		_:
			pass


func _on_voice_finished() -> void:
	if _suppress_voice_finish:
		return
	if _paused:
		return
	if _active_channel == "shloka" and _pending_narration_stream != null:
		var next_stream: AudioStream = _pending_narration_stream
		var next_text: String = _pending_narration_text
		_start_narration(next_stream, next_text)
		return

	_active_channel = ""
	_active_narration_text = ""
	_active_text = ""
	_last_known_pos = 0.0
	playback_state_changed.emit(false, "")
	_emit_transport_updated()
	if _current_chapter != null:
		chapter_sequence_finished.emit(_current_chapter.id)


func _on_cue_finished() -> void:
	if _suppress_cue_finish:
		return
	if _paused:
		return
	if _resume_stream != null and _current_chapter != null and _resume_chapter_id == _current_chapter.id:
		var stream: AudioStream = _resume_stream
		var pos: float = _resume_pos
		var text: String = _resume_text
		_clear_resume_state()
		_active_channel = "narration"
		_last_channel = "narration"
		_active_narration_text = text
		_active_text = text
		_last_known_pos = pos
		_seek_guard_frames = 3
		_reset_voice_gain()
		_voice_player.stream = stream
		_voice_player.play(pos)
		subtitle_changed.emit("Narration", text)
		playback_state_changed.emit(true, "narration")
		_emit_transport_updated()
		return

	_clear_resume_state()
	if _active_channel == "cue":
		_active_channel = ""
		_active_text = ""
		_last_known_pos = 0.0
		playback_state_changed.emit(false, "")
		_emit_transport_updated()


func _on_director_chapter_changed(_index: int, chapter: ChapterData) -> void:
	play_chapter_sequence(chapter)


func _on_director_explanation_requested(event_id: String, text: String) -> void:
	var clean: String = event_id.strip_edges()
	if clean == "leave_near" or clean == "step_back":
		pause_for_distance()
		return
	play_reactive_cue(event_id, text, false, false)
