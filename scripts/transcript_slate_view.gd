class_name TranscriptSlateView
extends VBoxContainer

signal action_triggered(action_id: String)
signal seek_requested(pos_sec: float)
signal expand_toggled(expanded: bool)

# Shared clinical dark-navy + gold/cyan design tokens (WCAG AA >= 4.5:1 verified against BG_BASE/BG_SURFACE)
const COLOR_BG_BASE: Color = Color(0.020, 0.055, 0.125, 1.0)
const COLOR_BG_SURFACE: Color = Color(0.036, 0.090, 0.188, 1.0)
const COLOR_BG_ELEVATED: Color = Color(0.055, 0.138, 0.275, 1.0)
const COLOR_BG_BTN_HOVER: Color = Color(0.092, 0.245, 0.435, 1.0)
const COLOR_BG_BTN_PRIMARY: Color = Color(0.088, 0.285, 0.365, 1.0)
const COLOR_BG_BTN_ACTIVE_CHIP: Color = Color(0.240, 0.182, 0.055, 1.0)
const COLOR_BG_BTN_DISABLED: Color = Color(0.026, 0.055, 0.110, 1.0)
const COLOR_BG_ACTIVE_SHLOKA: Color = Color(0.180, 0.140, 0.055, 1.0)
const COLOR_BG_ACTIVE_NARR: Color = Color(0.068, 0.180, 0.275, 1.0)
const COLOR_BG_PAUSED: Color = Color(0.180, 0.118, 0.032, 1.0)

const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_GOLD: Color = Color(0.96, 0.78, 0.33, 1.0)
const COLOR_AMBER: Color = Color(0.98, 0.74, 0.28, 1.0)
const COLOR_TEXT_PRIMARY: Color = Color(0.955, 0.972, 1.0, 1.0)
const COLOR_TEXT_BODY: Color = Color(0.863, 0.914, 0.980, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.596, 0.722, 0.863, 1.0)
const COLOR_TEXT_DISABLED: Color = Color(0.42, 0.50, 0.60, 1.0)
const COLOR_BORDER_SUBTLE: Color = Color(0.17, 0.33, 0.47, 1.0)
const COLOR_BORDER_GOLD_DIM: Color = Color(0.60, 0.47, 0.22, 1.0)

const SCROLL_LERP_SPEED: float = 8.0
const MANUAL_SCROLL_GRACE_SEC: float = 2.6

var compact_mode: bool = false
var _is_expanded: bool = false
var _audio_director: AudioDirector = null
var _chapter: ChapterData = null
var _is_active_scene: bool = true

var _sanskrit_reg: FontVariation = null
var _sanskrit_bold: FontVariation = null
var _ui_reg: FontVariation = null
var _ui_bold: FontVariation = null

# Header controls
var _status_lbl: Label = null
var _paused_badge: PanelContainer = null
var _paused_badge_lbl: Label = null
var _expand_btn: Button = null
var _title_lbl: Label = null
var _subtitle_lbl: Label = null

# Scrollable transcript controls
var _scroll_container: ScrollContainer = null
var _transcript_vbox: VBoxContainer = null
var _summary_lbl: Label = null
var _shloka_section: VBoxContainer = null
var _narration_section: VBoxContainer = null
var _shloka_rows: Array[Dictionary] = []
var _narration_rows: Array[Dictionary] = []
var _scroll_up_btn: Button = null
var _scroll_down_btn: Button = null

# Audio transport controls
var _time_pos_lbl: Label = null
var _time_dur_lbl: Label = null
var _seek_slider: HSlider = null
var _btn_back5: Button = null
var _btn_play: Button = null
var _btn_fwd5: Button = null
var _btn_shloka: Button = null
var _btn_narration: Button = null
var _footer_lbl: Label = null

# Shared styles
var _style_seg_idle: StyleBoxFlat = null
var _style_seg_shloka_active: StyleBoxFlat = null
var _style_seg_narr_active: StyleBoxFlat = null
var _style_btn_idle: StyleBoxFlat = null
var _style_btn_hover: StyleBoxFlat = null
var _style_btn_primary: StyleBoxFlat = null
var _style_btn_chip_active: StyleBoxFlat = null
var _style_btn_disabled: StyleBoxFlat = null

# Runtime state
var _active_channel: String = ""
var _active_seg_index: int = -1
var _last_dur_sec: float = 0.0
var _last_pos_sec: float = 0.0
var _is_playing: bool = false
var _is_paused: bool = false
var _is_distance_paused: bool = false
var _updating_slider_from_audio: bool = false
var _slider_dragging: bool = false
var _target_scroll_y: float = 0.0
var _scroll_lerp_active: bool = false
var _manual_scroll_hold_timer: float = 0.0
var _vr_hovered_id: String = ""
var _vr_buttons: Dictionary = {} # action_id -> Button
var _dirty_callback: Callable = Callable()


func setup(is_compact: bool, dirty_cb: Callable = Callable()) -> void:
	compact_mode = is_compact
	_dirty_callback = dirty_cb
	_sanskrit_reg = ShlokaScrollPanel.build_sanskrit_font(false)
	_sanskrit_bold = ShlokaScrollPanel.build_sanskrit_font(true)
	_ui_reg = ShlokaScrollPanel.build_ui_font(false)
	_ui_bold = ShlokaScrollPanel.build_ui_font(true)
	_init_styles()
	_build_layout()
	_refresh_transport_labels()


func bind_audio_director(director: AudioDirector) -> void:
	if _audio_director == director:
		return
	if _audio_director != null:
		if _audio_director.transport_updated.is_connected(_on_transport_updated):
			_audio_director.transport_updated.disconnect(_on_transport_updated)
		if _audio_director.distance_pause_changed.is_connected(_on_distance_pause_changed):
			_audio_director.distance_pause_changed.disconnect(_on_distance_pause_changed)
		if _audio_director.subtitle_changed.is_connected(_on_subtitle_changed):
			_audio_director.subtitle_changed.disconnect(_on_subtitle_changed)
	_audio_director = director
	if _audio_director != null:
		_audio_director.transport_updated.connect(_on_transport_updated)
		_audio_director.distance_pause_changed.connect(_on_distance_pause_changed)
		_audio_director.subtitle_changed.connect(_on_subtitle_changed)
		sync_from_audio()


func _process(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if _manual_scroll_hold_timer > 0.0:
		_manual_scroll_hold_timer = maxf(0.0, _manual_scroll_hold_timer - dt)

	if _scroll_lerp_active and _scroll_container != null:
		var max_scroll: float = _get_max_scroll_y()
		var clamped_target: float = clampf(_target_scroll_y, 0.0, max_scroll)
		var current: float = float(_scroll_container.scroll_vertical)
		var alpha: float = 1.0 - exp(-SCROLL_LERP_SPEED * dt)
		var next_val: float = lerpf(current, clamped_target, alpha)
		if absf(next_val - clamped_target) < 0.75:
			_scroll_container.scroll_vertical = int(round(clamped_target))
			_scroll_lerp_active = false
		else:
			_scroll_container.scroll_vertical = int(round(next_val))
		_notify_dirty()


func set_chapter_data(chapter: ChapterData, is_active_scene: bool = true, total_chapters: int = 12) -> void:
	_chapter = chapter
	_is_active_scene = is_active_scene
	if chapter == null:
		return

	if _status_lbl != null:
		if is_active_scene:
			_status_lbl.text = "ACTIVE  •  %02d / %02d" % [chapter.number, total_chapters]
			_status_lbl.add_theme_color_override("font_color", COLOR_CYAN)
		else:
			_status_lbl.text = "PREVIEW  •  %02d / %02d" % [chapter.number, total_chapters]
			_status_lbl.add_theme_color_override("font_color", COLOR_GOLD)

	if _title_lbl != null:
		_title_lbl.text = chapter.title
	if _subtitle_lbl != null:
		_subtitle_lbl.text = chapter.subtitle
		_subtitle_lbl.visible = not compact_mode and not chapter.subtitle.strip_edges().is_empty()

	_rebuild_transcript(chapter)
	_target_scroll_y = 0.0
	_scroll_lerp_active = false
	_manual_scroll_hold_timer = 0.0
	if _scroll_container != null:
		_scroll_container.scroll_vertical = 0

	sync_from_audio()
	_notify_dirty()


func set_scene_info_dict(entry: Dictionary, is_active_scene: bool) -> void:
	if entry.is_empty():
		return
	var temp := ChapterData.new()
	temp.id = str(entry.get("id", ""))
	temp.number = int(entry.get("number", 0))
	temp.title = str(entry.get("title", "Unknown"))
	temp.subtitle = str(entry.get("subtitle", ""))
	temp.summary = str(entry.get("summary", ""))
	temp.narration_text = str(entry.get("narration_text", entry.get("summary", "")))
	temp.shloka_text = str(entry.get("shloka_text", ""))
	temp.citation = str(entry.get("citation", ""))
	set_chapter_data(temp, is_active_scene, 12)


func sync_from_audio() -> void:
	if _audio_director == null:
		_active_channel = ""
		_last_pos_sec = 0.0
		_last_dur_sec = 0.0
		_is_playing = false
		_is_paused = false
		_is_distance_paused = false
		_refresh_transport_labels()
		_update_active_highlight("", -1)
		return

	_is_paused = _audio_director.is_paused()
	_is_distance_paused = _audio_director.is_paused_by_distance()
	_is_playing = _audio_director.is_playing_voice()
	_active_channel = _audio_director.get_active_channel()
	_last_pos_sec = _audio_director.get_playback_position_sec()
	_last_dur_sec = _audio_director.get_playback_duration_sec()
	var seg_idx: int = _audio_director.get_active_segment_index()
	_refresh_transport_labels()
	_update_active_highlight(_active_channel, seg_idx)
	_notify_dirty()


func set_expanded(expanded: bool) -> void:
	if _is_expanded == expanded:
		return
	_is_expanded = expanded
	if _expand_btn != null:
		_expand_btn.text = "Less" if _is_expanded else "More"
	if _subtitle_lbl != null and compact_mode:
		_subtitle_lbl.visible = _is_expanded and _chapter != null and not _chapter.subtitle.strip_edges().is_empty()
	expand_toggled.emit(_is_expanded)
	_notify_dirty()


func is_expanded() -> bool:
	return _is_expanded


func scroll_by(delta_px: float, instant: bool = false) -> void:
	if _scroll_container == null:
		return
	var max_y: float = _get_max_scroll_y()
	var base: float = _target_scroll_y if _scroll_lerp_active else float(_scroll_container.scroll_vertical)
	var next_y: float = clampf(base + delta_px, 0.0, max_y)
	_target_scroll_y = next_y
	_manual_scroll_hold_timer = MANUAL_SCROLL_GRACE_SEC
	if instant:
		_scroll_container.scroll_vertical = int(round(next_y))
		_scroll_lerp_active = false
	else:
		_scroll_lerp_active = true
	_notify_dirty()


func get_scroll_vertical() -> int:
	return _scroll_container.scroll_vertical if _scroll_container != null else 0


func get_max_scroll_vertical() -> float:
	return _get_max_scroll_y()


func get_active_segment_index() -> int:
	return _active_seg_index


func get_active_channel() -> String:
	return _active_channel


func get_shloka_segment_count() -> int:
	return _shloka_rows.size()


func get_narration_segment_count() -> int:
	return _narration_rows.size()


func get_summary_text() -> String:
	return _summary_lbl.text if _summary_lbl != null else ""


func is_distance_paused_badge_visible() -> bool:
	return _paused_badge != null and _paused_badge.visible


func get_paused_badge_text() -> String:
	return _paused_badge_lbl.text if _paused_badge_lbl != null else ""


func get_time_position_text() -> String:
	return _time_pos_lbl.text if _time_pos_lbl != null else "00:00"


func get_time_duration_text() -> String:
	return _time_dur_lbl.text if _time_dur_lbl != null else "00:00"


func get_play_button_text() -> String:
	return _btn_play.text if _btn_play != null else "Play"


func set_transport_state_direct(channel: String, pos_sec: float, dur_sec: float, is_playing: bool, is_paused: bool, is_distance_paused: bool = false, seg_idx: int = -1) -> void:
	_active_channel = channel
	_last_pos_sec = maxf(pos_sec, 0.0)
	_last_dur_sec = maxf(dur_sec, 0.0)
	_is_playing = is_playing
	_is_paused = is_paused
	_is_distance_paused = is_distance_paused
	_refresh_transport_labels()
	_update_active_highlight(channel, seg_idx)
	_notify_dirty()


func press_action(action_id: String) -> bool:
	match action_id:
		"back5":
			if _audio_director != null:
				_audio_director.skip_voice(-5.0)
			action_triggered.emit("back5")
			return true
		"play_pause":
			if _audio_director != null:
				_audio_director.toggle_play_pause()
			action_triggered.emit("play_pause")
			return true
		"fwd5":
			if _audio_director != null:
				_audio_director.skip_voice(5.0)
			action_triggered.emit("fwd5")
			return true
		"jump_shloka":
			if _btn_shloka != null and _btn_shloka.disabled:
				return false
			if _audio_director != null:
				_audio_director.jump_to_channel("shloka")
			action_triggered.emit("jump_shloka")
			return true
		"jump_narration":
			if _btn_narration != null and _btn_narration.disabled:
				return false
			if _audio_director != null:
				_audio_director.jump_to_channel("narration")
			action_triggered.emit("jump_narration")
			return true
		"scroll_up":
			scroll_by(-180.0 if not compact_mode else -64.0)
			action_triggered.emit("scroll_up")
			return true
		"scroll_down":
			scroll_by(180.0 if not compact_mode else 64.0)
			action_triggered.emit("scroll_down")
			return true
		"toggle_expand":
			set_expanded(not _is_expanded)
			action_triggered.emit("toggle_expand")
			return true
	return false


func set_seek_ratio(ratio: float) -> float:
	var clamped: float = clampf(ratio, 0.0, 1.0)
	var dur: float = _last_dur_sec
	if dur <= 0.0 and _audio_director != null:
		dur = _audio_director.get_playback_duration_sec()
	if dur <= 0.0:
		return 0.0
	var target: float = clamped * dur
	_last_pos_sec = target
	if _audio_director != null:
		target = _audio_director.seek_voice(target)
	seek_requested.emit(target)
	_refresh_transport_labels()
	_notify_dirty()
	return target


func handle_vr_pointer(vp_pos: Vector2, clicked: bool, dragging: bool = false) -> String:
	var hit_id: String = ""

	# 1. Check seek slider first (expanded vertical hitbox for comfortable laser aiming)
	if _seek_slider != null and _seek_slider.is_visible_in_tree():
		var sr: Rect2 = _seek_slider.get_global_rect().grow_individual(8.0, 14.0, 8.0, 14.0)
		if sr.has_point(vp_pos):
			hit_id = "seek_slider"
			if clicked or dragging:
				var ratio: float = clampf((vp_pos.x - _seek_slider.global_position.x) / maxf(_seek_slider.size.x, 1.0), 0.0, 1.0)
				set_seek_ratio(ratio)
			_set_vr_hovered(hit_id)
			return hit_id

	# 2. Check buttons
	for key: Variant in _vr_buttons.keys():
		var aid: String = str(key)
		var btn: Button = _vr_buttons[key] as Button
		if btn == null or not btn.is_visible_in_tree() or btn.disabled:
			continue
		if btn.get_global_rect().grow(3.0).has_point(vp_pos):
			hit_id = aid
			if clicked:
				press_action(aid)
			_set_vr_hovered(hit_id)
			return hit_id

	# 3. Check transcript segments inside clipped ScrollContainer rect
	if clicked and _scroll_container != null and _scroll_container.get_global_rect().has_point(vp_pos):
		for row: Dictionary in _shloka_rows:
			var panel: PanelContainer = row["panel"] as PanelContainer
			if panel != null and panel.is_visible_in_tree() and panel.get_global_rect().has_point(vp_pos):
				_on_segment_clicked("shloka", float(row["start_sec"]))
				_set_vr_hovered("seg_shloka")
				return "seg_shloka"
		for row: Dictionary in _narration_rows:
			var panel: PanelContainer = row["panel"] as PanelContainer
			if panel != null and panel.is_visible_in_tree() and panel.get_global_rect().has_point(vp_pos):
				_on_segment_clicked("narration", float(row["start_sec"]))
				_set_vr_hovered("seg_narration")
				return "seg_narration"

	_set_vr_hovered("")
	return ""


func clear_vr_hover() -> void:
	_set_vr_hovered("")


func _set_vr_hovered(id: String) -> void:
	if id == _vr_hovered_id:
		return
	_vr_hovered_id = id
	_refresh_button_styles()
	_notify_dirty()


func _notify_dirty() -> void:
	if _dirty_callback.is_valid():
		_dirty_callback.call()


func _init_styles() -> void:
	var pad_h: int = 8 if compact_mode else 14
	var pad_v: int = 3 if compact_mode else 6

	_style_seg_idle = StyleBoxFlat.new()
	_style_seg_idle.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_seg_idle.border_width_left = 2 if compact_mode else 3
	_style_seg_idle.border_color = Color(0.24, 0.42, 0.62, 0.35)
	_style_seg_idle.content_margin_left = pad_h
	_style_seg_idle.content_margin_right = pad_h
	_style_seg_idle.content_margin_top = pad_v
	_style_seg_idle.content_margin_bottom = pad_v
	_style_seg_idle.corner_radius_top_right = 4
	_style_seg_idle.corner_radius_bottom_right = 4

	_style_seg_shloka_active = _style_seg_idle.duplicate() as StyleBoxFlat
	_style_seg_shloka_active.bg_color = COLOR_BG_ACTIVE_SHLOKA
	_style_seg_shloka_active.border_width_left = 4 if compact_mode else 6
	_style_seg_shloka_active.border_color = COLOR_GOLD

	_style_seg_narr_active = _style_seg_idle.duplicate() as StyleBoxFlat
	_style_seg_narr_active.bg_color = COLOR_BG_ACTIVE_NARR
	_style_seg_narr_active.border_width_left = 4 if compact_mode else 6
	_style_seg_narr_active.border_color = COLOR_CYAN

	_style_btn_idle = _make_btn_style(COLOR_BG_ELEVATED, COLOR_BORDER_SUBTLE, 1)
	_style_btn_hover = _make_btn_style(COLOR_BG_BTN_HOVER, COLOR_CYAN, 2)
	_style_btn_primary = _make_btn_style(COLOR_BG_BTN_PRIMARY, COLOR_CYAN, 2)
	_style_btn_chip_active = _make_btn_style(COLOR_BG_BTN_ACTIVE_CHIP, COLOR_GOLD, 2)
	_style_btn_disabled = _make_btn_style(COLOR_BG_BTN_DISABLED, Color(0.14, 0.22, 0.32, 0.6), 1)


func _make_btn_style(bg: Color, border: Color, border_w: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = border_w
	s.border_width_top = border_w
	s.border_width_right = border_w
	s.border_width_bottom = border_w
	s.border_color = border
	var r: int = 5 if compact_mode else 8
	s.corner_radius_top_left = r
	s.corner_radius_top_right = r
	s.corner_radius_bottom_left = r
	s.corner_radius_bottom_right = r
	s.content_margin_left = 8 if compact_mode else 14
	s.content_margin_right = 8 if compact_mode else 14
	s.content_margin_top = 2 if compact_mode else 6
	s.content_margin_bottom = 2 if compact_mode else 6
	return s


func _build_layout() -> void:
	add_theme_constant_override("separation", 3 if compact_mode else 10)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL

	# --- Header ---
	var header_top := HBoxContainer.new()
	header_top.add_theme_constant_override("separation", 8 if compact_mode else 12)
	add_child(header_top)

	var pip := ColorRect.new()
	pip.color = COLOR_CYAN
	pip.custom_minimum_size = Vector2(3, 14) if compact_mode else Vector2(6, 26)
	pip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_top.add_child(pip)

	_status_lbl = Label.new()
	_status_lbl.text = "ACTIVE  •  01 / 12"
	_status_lbl.add_theme_font_override("font", _ui_bold)
	_status_lbl.add_theme_font_size_override("font_size", 10 if compact_mode else 17)
	_status_lbl.add_theme_color_override("font_color", COLOR_CYAN)
	header_top.add_child(_status_lbl)

	# Non-annoying paused badge
	_paused_badge = PanelContainer.new()
	_paused_badge.visible = false
	var pb_style := StyleBoxFlat.new()
	pb_style.bg_color = COLOR_BG_PAUSED
	pb_style.border_width_left = 1
	pb_style.border_width_top = 1
	pb_style.border_width_right = 1
	pb_style.border_width_bottom = 1
	pb_style.border_color = COLOR_AMBER
	pb_style.corner_radius_top_left = 4
	pb_style.corner_radius_top_right = 4
	pb_style.corner_radius_bottom_left = 4
	pb_style.corner_radius_bottom_right = 4
	pb_style.content_margin_left = 6 if compact_mode else 12
	pb_style.content_margin_right = 6 if compact_mode else 12
	pb_style.content_margin_top = 1 if compact_mode else 3
	pb_style.content_margin_bottom = 1 if compact_mode else 3
	_paused_badge.add_theme_stylebox_override("panel", pb_style)
	header_top.add_child(_paused_badge)

	_paused_badge_lbl = Label.new()
	_paused_badge_lbl.text = "Paused — move closer or press Play"
	_paused_badge_lbl.add_theme_font_override("font", _ui_bold)
	_paused_badge_lbl.add_theme_font_size_override("font_size", 10 if compact_mode else 15)
	_paused_badge_lbl.add_theme_color_override("font_color", COLOR_AMBER)
	_paused_badge.add_child(_paused_badge_lbl)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_top.add_child(spacer)

	if compact_mode:
		_expand_btn = _create_button("More", "toggle_expand", Vector2(46, 18), 10)
		header_top.add_child(_expand_btn)

	_title_lbl = Label.new()
	_title_lbl.text = "SCENE 1 – WELCOME"
	_title_lbl.add_theme_font_override("font", _ui_bold)
	_title_lbl.add_theme_font_size_override("font_size", 14 if compact_mode else 28)
	_title_lbl.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(_title_lbl)

	_subtitle_lbl = Label.new()
	_subtitle_lbl.text = ""
	_subtitle_lbl.add_theme_font_override("font", _ui_reg)
	_subtitle_lbl.add_theme_font_size_override("font_size", 11 if compact_mode else 18)
	_subtitle_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	_subtitle_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_subtitle_lbl.visible = not compact_mode
	add_child(_subtitle_lbl)

	# --- Scrollable Transcript Region ---
	var body_row := HBoxContainer.new()
	body_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 4 if compact_mode else 10)
	add_child(body_row)

	var transcript_card := PanelContainer.new()
	transcript_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	transcript_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tc_style := StyleBoxFlat.new()
	tc_style.bg_color = COLOR_BG_SURFACE
	tc_style.border_width_left = 1
	tc_style.border_width_top = 1
	tc_style.border_width_right = 1
	tc_style.border_width_bottom = 1
	tc_style.border_color = COLOR_BORDER_SUBTLE
	tc_style.corner_radius_top_left = 6 if compact_mode else 10
	tc_style.corner_radius_top_right = 6 if compact_mode else 10
	tc_style.corner_radius_bottom_left = 6 if compact_mode else 10
	tc_style.corner_radius_bottom_right = 6 if compact_mode else 10
	tc_style.content_margin_left = 6 if compact_mode else 14
	tc_style.content_margin_right = 4 if compact_mode else 10
	tc_style.content_margin_top = 5 if compact_mode else 12
	tc_style.content_margin_bottom = 5 if compact_mode else 12
	transcript_card.add_theme_stylebox_override("panel", tc_style)
	body_row.add_child(transcript_card)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll_container.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_scroll_container.follow_focus = false
	_scroll_container.clip_contents = true
	_style_scrollbar(_scroll_container.get_v_scroll_bar())
	_scroll_container.gui_input.connect(_on_scroll_gui_input)
	transcript_card.add_child(_scroll_container)

	var inner_margin := MarginContainer.new()
	inner_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner_margin.add_theme_constant_override("margin_right", 8 if compact_mode else 14)
	_scroll_container.add_child(inner_margin)

	_transcript_vbox = VBoxContainer.new()
	_transcript_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_transcript_vbox.add_theme_constant_override("separation", 4 if compact_mode else 10)
	inner_margin.add_child(_transcript_vbox)

	# Summary block
	var sum_hdr := Label.new()
	sum_hdr.text = "SUMMARY"
	sum_hdr.add_theme_font_override("font", _ui_bold)
	sum_hdr.add_theme_font_size_override("font_size", 10 if compact_mode else 15)
	sum_hdr.add_theme_color_override("font_color", COLOR_GOLD)
	_transcript_vbox.add_child(sum_hdr)

	_summary_lbl = Label.new()
	_summary_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_summary_lbl.add_theme_font_override("font", _ui_reg)
	_summary_lbl.add_theme_font_size_override("font_size", 12 if compact_mode else 20)
	_summary_lbl.add_theme_color_override("font_color", COLOR_TEXT_BODY)
	_summary_lbl.add_theme_constant_override("line_spacing", 2 if compact_mode else 5)
	_transcript_vbox.add_child(_summary_lbl)

	# Shloka section
	_shloka_section = VBoxContainer.new()
	_shloka_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shloka_section.add_theme_constant_override("separation", 3 if compact_mode else 6)
	_transcript_vbox.add_child(_shloka_section)

	# Narration section
	_narration_section = VBoxContainer.new()
	_narration_section.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_narration_section.add_theme_constant_override("separation", 3 if compact_mode else 6)
	_transcript_vbox.add_child(_narration_section)

	# Right-side scroll buttons (prominent on VR wrist slate; optional on desktop)
	if not compact_mode:
		var scroll_col := VBoxContainer.new()
		scroll_col.custom_minimum_size = Vector2(68, 0)
		scroll_col.add_theme_constant_override("separation", 10)
		scroll_col.alignment = BoxContainer.ALIGNMENT_CENTER
		body_row.add_child(scroll_col)

		_scroll_up_btn = _create_button("Up", "scroll_up", Vector2(68, 64), 20)
		_scroll_up_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll_col.add_child(_scroll_up_btn)

		_scroll_down_btn = _create_button("Dn", "scroll_down", Vector2(68, 64), 20)
		_scroll_down_btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll_col.add_child(_scroll_down_btn)

	# --- Audio Transport Bar ---
	var transport_card := PanelContainer.new()
	var tr_style := StyleBoxFlat.new()
	tr_style.bg_color = COLOR_BG_SURFACE
	tr_style.border_width_left = 1
	tr_style.border_width_top = 2 if not compact_mode else 1
	tr_style.border_width_right = 1
	tr_style.border_width_bottom = 1
	tr_style.border_color = COLOR_BORDER_GOLD_DIM
	tr_style.corner_radius_top_left = 6 if compact_mode else 10
	tr_style.corner_radius_top_right = 6 if compact_mode else 10
	tr_style.corner_radius_bottom_left = 6 if compact_mode else 10
	tr_style.corner_radius_bottom_right = 6 if compact_mode else 10
	tr_style.content_margin_left = 8 if compact_mode else 14
	tr_style.content_margin_right = 8 if compact_mode else 14
	tr_style.content_margin_top = 3 if compact_mode else 10
	tr_style.content_margin_bottom = 3 if compact_mode else 10
	transport_card.add_theme_stylebox_override("panel", tr_style)
	add_child(transport_card)

	var tr_vbox := VBoxContainer.new()
	tr_vbox.add_theme_constant_override("separation", 3 if compact_mode else 8)
	transport_card.add_child(tr_vbox)

	# Progress row
	var prog_row := HBoxContainer.new()
	prog_row.add_theme_constant_override("separation", 6 if compact_mode else 12)
	tr_vbox.add_child(prog_row)

	_time_pos_lbl = Label.new()
	_time_pos_lbl.text = "00:00"
	_time_pos_lbl.custom_minimum_size = Vector2(36, 0) if compact_mode else Vector2(64, 0)
	_time_pos_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_time_pos_lbl.add_theme_font_override("font", _ui_bold)
	_time_pos_lbl.add_theme_font_size_override("font_size", 10 if compact_mode else 18)
	_time_pos_lbl.add_theme_color_override("font_color", COLOR_CYAN)
	prog_row.add_child(_time_pos_lbl)

	_seek_slider = HSlider.new()
	_seek_slider.min_value = 0.0
	_seek_slider.max_value = 100.0
	_seek_slider.step = 0.1
	_seek_slider.value = 0.0
	_seek_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_seek_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_seek_slider.custom_minimum_size = Vector2(100, 14) if compact_mode else Vector2(200, 32)
	_seek_slider.focus_mode = Control.FOCUS_NONE
	_style_slider(_seek_slider)
	_seek_slider.drag_started.connect(func() -> void: _slider_dragging = true)
	_seek_slider.drag_ended.connect(_on_slider_drag_ended)
	_seek_slider.value_changed.connect(_on_slider_value_changed)
	prog_row.add_child(_seek_slider)

	_time_dur_lbl = Label.new()
	_time_dur_lbl.text = "00:00"
	_time_dur_lbl.custom_minimum_size = Vector2(36, 0) if compact_mode else Vector2(64, 0)
	_time_dur_lbl.add_theme_font_override("font", _ui_bold)
	_time_dur_lbl.add_theme_font_size_override("font_size", 10 if compact_mode else 18)
	_time_dur_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
	prog_row.add_child(_time_dur_lbl)

	# Buttons row
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 5 if compact_mode else 10)
	tr_vbox.add_child(btn_row)

	var btn_h: int = 21 if compact_mode else 46
	var btn_fs: int = 10 if compact_mode else 19

	_btn_back5 = _create_button("-5s", "back5", Vector2(38, btn_h) if compact_mode else Vector2(78, btn_h), btn_fs)
	_btn_play = _create_button("Play", "play_pause", Vector2(54, btn_h) if compact_mode else Vector2(114, btn_h), btn_fs)
	_btn_fwd5 = _create_button("+5s", "fwd5", Vector2(38, btn_h) if compact_mode else Vector2(78, btn_h), btn_fs)
	btn_row.add_child(_btn_back5)
	btn_row.add_child(_btn_play)
	btn_row.add_child(_btn_fwd5)

	var chip_spacer := Control.new()
	chip_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn_row.add_child(chip_spacer)

	_btn_shloka = _create_button("Shloka", "jump_shloka", Vector2(58, btn_h) if compact_mode else Vector2(126, btn_h), btn_fs)
	_btn_narration = _create_button("Narration", "jump_narration", Vector2(72, btn_h) if compact_mode else Vector2(148, btn_h), btn_fs)
	btn_row.add_child(_btn_shloka)
	btn_row.add_child(_btn_narration)

	if not compact_mode:
		_footer_lbl = Label.new()
		_footer_lbl.text = "[Menu] Hide/Show  •  [R-Stick Y] Scroll  •  [Hold Meta] Recenter"
		_footer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_footer_lbl.add_theme_font_override("font", _ui_bold)
		_footer_lbl.add_theme_font_size_override("font_size", 15)
		_footer_lbl.add_theme_color_override("font_color", COLOR_TEXT_MUTED)
		add_child(_footer_lbl)

	_refresh_button_styles()


func _create_button(text_val: String, action_id: String, min_sz: Vector2, font_sz: int) -> Button:
	var btn := Button.new()
	btn.text = text_val
	btn.custom_minimum_size = min_sz
	btn.focus_mode = Control.FOCUS_NONE
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.add_theme_font_override("font", _ui_bold)
	btn.add_theme_font_size_override("font_size", font_sz)
	btn.add_theme_color_override("font_color", COLOR_TEXT_PRIMARY)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COLOR_CYAN)
	btn.add_theme_color_override("font_disabled_color", COLOR_TEXT_DISABLED)
	btn.add_theme_stylebox_override("normal", _style_btn_idle)
	btn.add_theme_stylebox_override("hover", _style_btn_hover)
	btn.add_theme_stylebox_override("pressed", _style_btn_primary)
	btn.add_theme_stylebox_override("disabled", _style_btn_disabled)
	btn.pressed.connect(func() -> void: press_action(action_id))
	_vr_buttons[action_id] = btn
	return btn


func _style_scrollbar(bar: VScrollBar) -> void:
	if bar == null:
		return
	var grab := StyleBoxFlat.new()
	grab.bg_color = Color(0.28, 0.72, 0.90, 0.78)
	grab.corner_radius_top_left = 4
	grab.corner_radius_top_right = 4
	grab.corner_radius_bottom_left = 4
	grab.corner_radius_bottom_right = 4
	var grab_hi := grab.duplicate() as StyleBoxFlat
	grab_hi.bg_color = COLOR_CYAN
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.05, 0.11, 0.22, 0.9)
	track.corner_radius_top_left = 4
	track.corner_radius_top_right = 4
	track.corner_radius_bottom_left = 4
	track.corner_radius_bottom_right = 4
	bar.custom_minimum_size = Vector2(7 if compact_mode else 12, 0)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", grab_hi)
	bar.add_theme_stylebox_override("grabber_pressed", grab_hi)
	bar.add_theme_stylebox_override("scroll", track)


func _style_slider(slider: HSlider) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.08, 0.17, 0.30, 1.0)
	track.content_margin_top = 3 if compact_mode else 6
	track.content_margin_bottom = 3 if compact_mode else 6
	track.corner_radius_top_left = 3
	track.corner_radius_top_right = 3
	track.corner_radius_bottom_left = 3
	track.corner_radius_bottom_right = 3

	var fill := StyleBoxFlat.new()
	fill.bg_color = COLOR_CYAN
	fill.content_margin_top = 3 if compact_mode else 6
	fill.content_margin_bottom = 3 if compact_mode else 6
	fill.corner_radius_top_left = 3
	fill.corner_radius_top_right = 3
	fill.corner_radius_bottom_left = 3
	fill.corner_radius_bottom_right = 3

	var grab_tex := _make_circle_texture(12 if compact_mode else 24, COLOR_GOLD)
	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill)
	slider.add_theme_icon_override("grabber", grab_tex)
	slider.add_theme_icon_override("grabber_highlight", grab_tex)


static func _make_circle_texture(diameter: int, color: Color) -> ImageTexture:
	var d: int = maxi(diameter, 8)
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var center: float = (float(d) - 1.0) * 0.5
	var r: float = float(d) * 0.45
	for y: int in d:
		for x: int in d:
			var dist: float = Vector2(float(x) - center, float(y) - center).length()
			var alpha: float = clampf(r + 0.6 - dist, 0.0, 1.0)
			img.set_pixel(x, y, Color(color.r, color.g, color.b, alpha))
	return ImageTexture.create_from_image(img)


func _rebuild_transcript(chapter: ChapterData) -> void:
	# Summary display (display-only arrow substitution; ChapterData stays verbatim)
	var display_summary: String = chapter.summary.replace("\n↓\n", " -> ")
	if chapter.station_type == "summary" and "|" in display_summary:
		var lines := PackedStringArray()
		for raw_line: String in display_summary.split("\n", false):
			var parts: PackedStringArray = raw_line.split("|", false)
			if parts.size() >= 3:
				lines.append("%s (%s): %s" % [parts[0].strip_edges(), parts[1].strip_edges(), parts[2].strip_edges()])
			else:
				lines.append(raw_line.strip_edges())
		display_summary = "\n".join(lines)
	_summary_lbl.text = display_summary

	# Clear dynamic sections
	_clear_children(_shloka_section)
	_clear_children(_narration_section)
	_shloka_rows.clear()
	_narration_rows.clear()

	# Shloka section (HarfBuzz Devanagari serif)
	var has_shloka: bool = chapter.has_shloka()
	_shloka_section.visible = has_shloka
	if has_shloka:
		var sh_hdr := Label.new()
		sh_hdr.text = "SHLOKA" + (("  •  " + chapter.citation) if not chapter.citation.strip_edges().is_empty() else "")
		sh_hdr.add_theme_font_override("font", _sanskrit_bold if not chapter.citation.is_empty() else _ui_bold)
		sh_hdr.add_theme_font_size_override("font_size", 10 if compact_mode else 16)
		sh_hdr.add_theme_color_override("font_color", COLOR_GOLD)
		_shloka_section.add_child(sh_hdr)

		var sh_dur: float = _get_channel_duration("shloka")
		var sh_segs: Array[Dictionary] = _get_segments_for(chapter.shloka_text, sh_dur)
		for seg: Dictionary in sh_segs:
			var row_dict: Dictionary = _create_segment_row("shloka", seg, true)
			_shloka_section.add_child(row_dict["panel"] as Node)
			_shloka_rows.append(row_dict)

	# Narration section (FULL verbatim narration_text)
	var has_narr: bool = not chapter.narration_text.strip_edges().is_empty()
	_narration_section.visible = has_narr
	if has_narr:
		var nr_hdr := Label.new()
		nr_hdr.text = "NARRATOR TRANSCRIPT (VERBATIM)"
		nr_hdr.add_theme_font_override("font", _ui_bold)
		nr_hdr.add_theme_font_size_override("font_size", 10 if compact_mode else 15)
		nr_hdr.add_theme_color_override("font_color", COLOR_CYAN)
		_narration_section.add_child(nr_hdr)

		var nr_dur: float = _get_channel_duration("narration")
		var nr_segs: Array[Dictionary] = _get_segments_for(chapter.narration_text, nr_dur)
		for seg: Dictionary in nr_segs:
			var row_dict: Dictionary = _create_segment_row("narration", seg, false)
			_narration_section.add_child(row_dict["panel"] as Node)
			_narration_rows.append(row_dict)


func _create_segment_row(channel: String, seg: Dictionary, is_sanskrit: bool) -> Dictionary:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	panel.add_theme_stylebox_override("panel", _style_seg_idle)

	var lbl := Label.new()
	lbl.text = str(seg["text"])
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_font_override("font", _sanskrit_reg if is_sanskrit else _ui_reg)
	lbl.add_theme_font_size_override("font_size", (12 if compact_mode else 22) if is_sanskrit else (12 if compact_mode else 20))
	lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.80, 1.0) if is_sanskrit else COLOR_TEXT_BODY)
	lbl.add_theme_constant_override("line_spacing", 2 if compact_mode else 5)
	panel.add_child(lbl)

	var start_sec: float = float(seg["start_sec"])
	panel.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				_on_segment_clicked(channel, start_sec)
	)

	return {
		"panel": panel,
		"label": lbl,
		"start_sec": start_sec,
		"end_sec": float(seg["end_sec"]),
		"is_sanskrit": is_sanskrit,
	}


func _on_segment_clicked(channel: String, start_sec: float) -> void:
	if _audio_director == null:
		return
	if _audio_director.get_active_channel() != channel or not _audio_director.is_playing_voice():
		_audio_director.jump_to_channel(channel)
	_audio_director.seek_voice(start_sec)
	_manual_scroll_hold_timer = 0.0
	_notify_dirty()


func _update_active_highlight(channel: String, seg_idx: int) -> void:
	_active_seg_index = seg_idx
	var target_panel: PanelContainer = null

	for i: int in _shloka_rows.size():
		var row: Dictionary = _shloka_rows[i]
		var panel: PanelContainer = row["panel"] as PanelContainer
		var lbl: Label = row["label"] as Label
		var active: bool = (channel == "shloka" and i == seg_idx)
		panel.add_theme_stylebox_override("panel", _style_seg_shloka_active if active else _style_seg_idle)
		lbl.add_theme_font_override("font", _sanskrit_bold if active else _sanskrit_reg)
		lbl.add_theme_color_override("font_color", Color.WHITE if active else Color(0.95, 0.90, 0.78, 0.90))
		if active:
			target_panel = panel

	for i: int in _narration_rows.size():
		var row: Dictionary = _narration_rows[i]
		var panel: PanelContainer = row["panel"] as PanelContainer
		var lbl: Label = row["label"] as Label
		var active: bool = (channel == "narration" and i == seg_idx)
		panel.add_theme_stylebox_override("panel", _style_seg_narr_active if active else _style_seg_idle)
		lbl.add_theme_font_override("font", _ui_bold if active else _ui_reg)
		lbl.add_theme_color_override("font_color", Color.WHITE if active else COLOR_TEXT_BODY)
		if active:
			target_panel = panel

	if target_panel != null and _scroll_container != null and _manual_scroll_hold_timer <= 0.0 and target_panel.size.y > 0.0:
		var section_ctrl: Control = target_panel.get_parent_control()
		var section_y: float = section_ctrl.position.y if section_ctrl != null else 0.0
		var vp_h: float = maxf(_scroll_container.size.y, 40.0)
		var row_top: float = target_panel.position.y + section_y
		var desired_y: float = (row_top - 4.0) if compact_mode else (row_top + target_panel.size.y * 0.5 - vp_h * 0.42)
		_target_scroll_y = clampf(desired_y, 0.0, _get_max_scroll_y())
		_scroll_lerp_active = true


func _refresh_transport_labels() -> void:
	if _time_pos_lbl != null:
		_time_pos_lbl.text = _format_mmss(_last_pos_sec)
	if _time_dur_lbl != null:
		_time_dur_lbl.text = _format_mmss(_last_dur_sec)

	if _seek_slider != null and not _slider_dragging:
		_updating_slider_from_audio = true
		var max_val: float = maxf(_last_dur_sec, 0.01)
		_seek_slider.max_value = max_val
		_seek_slider.value = clampf(_last_pos_sec, 0.0, max_val) if _last_dur_sec > 0.0 else 0.0
		_seek_slider.editable = _last_dur_sec > 0.0
		_updating_slider_from_audio = false

	if _btn_play != null:
		_btn_play.text = "Pause" if (_is_playing and not _is_paused) else "Play"

	if _paused_badge != null and _paused_badge_lbl != null:
		if _is_distance_paused:
			_paused_badge.visible = true
			_paused_badge_lbl.text = "Paused — move closer or press Play"
		elif _is_paused:
			_paused_badge.visible = true
			_paused_badge_lbl.text = "Paused"
		else:
			_paused_badge.visible = false

	var has_sh: bool = (_audio_director != null and _audio_director.has_channel("shloka")) or (_chapter != null and _chapter.has_shloka() and not _chapter.shloka_audio_path.is_empty())
	var has_nr: bool = (_audio_director != null and _audio_director.has_channel("narration")) or (_chapter != null and not _chapter.narration_audio_path.is_empty())
	if _btn_shloka != null:
		_btn_shloka.disabled = not has_sh
	if _btn_narration != null:
		_btn_narration.disabled = not has_nr

	_refresh_button_styles()


func _refresh_button_styles() -> void:
	for key: Variant in _vr_buttons.keys():
		var aid: String = str(key)
		var btn: Button = _vr_buttons[key] as Button
		if btn == null:
			continue
		if btn.disabled:
			btn.add_theme_stylebox_override("normal", _style_btn_disabled)
			continue
		if aid == _vr_hovered_id:
			btn.add_theme_stylebox_override("normal", _style_btn_hover)
		elif aid == "play_pause":
			btn.add_theme_stylebox_override("normal", _style_btn_primary)
		elif aid == "jump_shloka" and _active_channel == "shloka":
			btn.add_theme_stylebox_override("normal", _style_btn_chip_active)
		elif aid == "jump_narration" and _active_channel == "narration":
			btn.add_theme_stylebox_override("normal", _style_btn_chip_active)
		else:
			btn.add_theme_stylebox_override("normal", _style_btn_idle)


func _on_scroll_gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_manual_scroll_hold_timer = MANUAL_SCROLL_GRACE_SEC
			_scroll_lerp_active = false
	elif ev is InputEventPanGesture:
		_manual_scroll_hold_timer = MANUAL_SCROLL_GRACE_SEC
		_scroll_lerp_active = false


func _on_slider_drag_ended(value_changed: bool) -> void:
	_slider_dragging = false
	if value_changed and _seek_slider != null and _audio_director != null:
		_audio_director.seek_voice(_seek_slider.value)
		seek_requested.emit(_seek_slider.value)
	_notify_dirty()


func _on_slider_value_changed(val: float) -> void:
	if _updating_slider_from_audio:
		return
	_last_pos_sec = val
	if _time_pos_lbl != null:
		_time_pos_lbl.text = _format_mmss(val)
	if not _slider_dragging and _audio_director != null:
		_audio_director.seek_voice(val)
		seek_requested.emit(val)
	_notify_dirty()


func _on_transport_updated(channel: String, pos_sec: float, dur_sec: float, is_playing: bool, is_paused: bool) -> void:
	_active_channel = channel
	_last_pos_sec = maxf(pos_sec, 0.0)
	_last_dur_sec = maxf(dur_sec, 0.0)
	_is_playing = is_playing
	_is_paused = is_paused
	if _audio_director != null:
		_is_distance_paused = _audio_director.is_paused_by_distance()
	var seg_idx: int = _audio_director.get_active_segment_index() if _audio_director != null else -1
	_refresh_transport_labels()
	_update_active_highlight(channel, seg_idx)
	_notify_dirty()


func _on_distance_pause_changed(paused: bool) -> void:
	_is_distance_paused = paused
	if paused:
		_is_paused = true
	elif _audio_director != null:
		_is_paused = _audio_director.is_paused()
	_refresh_transport_labels()
	_notify_dirty()


func _on_subtitle_changed(_speaker: String, _text: String) -> void:
	if _audio_director != null:
		_active_channel = _audio_director.get_active_channel()
		var seg_idx: int = _audio_director.get_active_segment_index()
		_update_active_highlight(_active_channel, seg_idx)
		_notify_dirty()


func _get_channel_duration(channel: String) -> float:
	if _chapter == null:
		return 0.0
	var path: String = _chapter.shloka_audio_path if channel == "shloka" else _chapter.narration_audio_path
	if path.strip_edges().is_empty():
		return 0.0
	var stream: AudioStream = AudioDirector.load_audio_stream(path)
	return stream.get_length() if stream != null else 0.0


func _get_segments_for(raw_text: String, dur: float) -> Array[Dictionary]:
	if _audio_director != null:
		return _audio_director.get_active_transcript_segments(raw_text, dur)
	var tmp := AudioDirector.new()
	var segs: Array[Dictionary] = tmp.get_active_transcript_segments(raw_text, dur)
	tmp.free()
	return segs


func _get_max_scroll_y() -> float:
	if _scroll_container == null or _transcript_vbox == null:
		return 0.0
	return maxf(_transcript_vbox.size.y - _scroll_container.size.y, 0.0)


static func _format_mmss(sec: float) -> String:
	var s: int = maxi(int(floor(sec + 0.05)), 0)
	var m: int = s / 60
	var rem: int = s % 60
	return "%02d:%02d" % [m, rem]


static func _clear_children(node: Node) -> void:
	for c: Node in node.get_children():
		node.remove_child(c)
		c.queue_free()
