class_name AudioDirector
extends Node

signal subtitle_changed(speaker: String, text: String)
signal cue_played(event_id: String, text: String)
signal chapter_sequence_finished(chapter_id: String)
signal playback_state_changed(is_playing: bool, channel: String)
signal mute_changed(muted: bool)

const BUS_MASTER: StringName = &"Master"
const BUS_AMBIENCE: StringName = &"Ambience"
const BUS_SFX: StringName = &"SFX"
const BUS_VOICE: StringName = &"Voice"

const AMBIENCE_PATH: String = "res://assests/audio/ambience/lab_ambience.ogg"
const CUE_BASE_DIR: String = "res://assests/audio/cues/"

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

var _resume_stream: AudioStream = null
var _resume_pos: float = 0.0
var _resume_text: String = ""
var _resume_chapter_id: String = ""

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
	_sequence_gen += 1
	var gen: int = _sequence_gen

	if chapter == null:
		subtitle_changed.emit("", "")
		playback_state_changed.emit(false, "")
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
		_active_narration_text = ""
		_voice_player.stream = shloka_stream
		_voice_player.play()
		subtitle_changed.emit("Shloka", chapter.shloka_text)
		playback_state_changed.emit(true, "shloka")
		return

	if narration_stream != null:
		_start_narration(narration_stream, chapter.narration_text)
		return

	# Graceful fallback when optional audio files are absent.
	_active_channel = ""
	if not chapter.narration_text.strip_edges().is_empty():
		subtitle_changed.emit("Narration", chapter.narration_text)
	elif not chapter.shloka_text.strip_edges().is_empty():
		subtitle_changed.emit("Shloka", chapter.shloka_text)
	playback_state_changed.emit(false, "")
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
			_resume_pos = _voice_player.get_playback_position()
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
		_clear_resume_state()
		_pending_narration_stream = null
		_pending_narration_text = ""
		_suppress_voice_finish = true
		_voice_player.stop()
		_suppress_voice_finish = false
		_suppress_cue_finish = true
		_cue_player.stop()
		_suppress_cue_finish = false

	_event_last_msec[canonical_id] = now_msec
	_last_global_cue_msec = now_msec
	_play_subtle_cue_sfx(canonical_id)

	if cue_stream != null:
		_cue_gen += 1
		_active_channel = "cue"
		_cue_player.stream = cue_stream
		_cue_player.play()
		if not display_text.is_empty():
			subtitle_changed.emit("Guide", display_text)
		cue_played.emit(clean_id, display_text)
		playback_state_changed.emit(true, "cue")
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
	_active_narration_text = text
	_voice_player.stream = stream
	_voice_player.play()
	subtitle_changed.emit("Narration", text)
	playback_state_changed.emit(true, "narration")


func _stop_voice_and_cue_internal(emit_clear_gen: bool) -> void:
	if emit_clear_gen:
		_sequence_gen += 1
	_cue_gen += 1
	_pending_narration_stream = null
	_pending_narration_text = ""
	_active_narration_text = ""
	_clear_resume_state()
	_active_channel = ""

	_suppress_voice_finish = true
	_voice_player.stop()
	_suppress_voice_finish = false

	_suppress_cue_finish = true
	_cue_player.stop()
	_suppress_cue_finish = false


func _clear_resume_state() -> void:
	_resume_stream = null
	_resume_pos = 0.0
	_resume_text = ""
	_resume_chapter_id = ""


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
	if _active_channel == "shloka" and _pending_narration_stream != null:
		var next_stream: AudioStream = _pending_narration_stream
		var next_text: String = _pending_narration_text
		_start_narration(next_stream, next_text)
		return

	_active_channel = ""
	_active_narration_text = ""
	playback_state_changed.emit(false, "")
	if _current_chapter != null:
		chapter_sequence_finished.emit(_current_chapter.id)


func _on_cue_finished() -> void:
	if _suppress_cue_finish:
		return
	if _resume_stream != null and _current_chapter != null and _resume_chapter_id == _current_chapter.id:
		var stream: AudioStream = _resume_stream
		var pos: float = _resume_pos
		var text: String = _resume_text
		_clear_resume_state()
		_active_channel = "narration"
		_active_narration_text = text
		_voice_player.stream = stream
		_voice_player.play(pos)
		subtitle_changed.emit("Narration", text)
		playback_state_changed.emit(true, "narration")
		return

	_clear_resume_state()
	if _active_channel == "cue":
		_active_channel = ""
		playback_state_changed.emit(false, "")


func _on_director_chapter_changed(_index: int, chapter: ChapterData) -> void:
	play_chapter_sequence(chapter)


func _on_director_explanation_requested(event_id: String, text: String) -> void:
	play_reactive_cue(event_id, text, false, false)
