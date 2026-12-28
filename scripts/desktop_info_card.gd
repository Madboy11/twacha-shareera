class_name DesktopInfoCard
extends PanelContainer

const CARD_WIDTH: float = 488.0
const COMPACT_HEIGHT: float = 182.0
const EXPANDED_HEIGHT: float = 420.0
const RIGHT_MARGIN: float = 16.0
const TOP_MARGIN: float = 12.0

const OPEN_LERP_SPEED: float = 16.0
const CLOSE_LERP_SPEED: float = 18.0
const HEIGHT_LERP_SPEED: float = 14.0

var _slate_view: TranscriptSlateView = null
var _is_open: bool = true
var _anim_open: float = 1.0
var _anim_height: float = COMPACT_HEIGHT
var _is_animating_open: bool = false
var _is_animating_height: bool = false


func _ready() -> void:
	anchor_left = 1.0
	anchor_right = 1.0
	anchor_top = 0.0
	anchor_bottom = 0.0
	offset_left = -(RIGHT_MARGIN + CARD_WIDTH)
	offset_right = -RIGHT_MARGIN
	offset_top = TOP_MARGIN
	offset_bottom = TOP_MARGIN + COMPACT_HEIGHT
	pivot_offset = Vector2(CARD_WIDTH, 0.0)
	clip_contents = true

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.020, 0.055, 0.125, 0.94)
	style.border_width_left = 1
	style.border_width_top = 2
	style.border_width_right = 1
	style.border_width_bottom = 2
	style.border_color = TranscriptSlateView.COLOR_CYAN
	style.corner_radius_top_left = 8
	style.corner_radius_top_right = 8
	style.corner_radius_bottom_left = 8
	style.corner_radius_bottom_right = 8
	style.content_margin_left = 10
	style.content_margin_right = 10
	style.content_margin_top = 7
	style.content_margin_bottom = 7
	add_theme_stylebox_override("panel", style)

	_slate_view = TranscriptSlateView.new()
	_slate_view.name = "TranscriptSlateView"
	_slate_view.setup(true)
	_slate_view.expand_toggled.connect(_on_expand_toggled)
	add_child(_slate_view)

	_anim_open = 1.0 if visible else 0.0
	_is_open = visible
	_apply_open_visuals()


func _process(delta: float) -> void:
	var dt: float = maxf(delta, 0.0)
	if _is_animating_height:
		var target_h: float = EXPANDED_HEIGHT if (_slate_view != null and _slate_view.is_expanded()) else COMPACT_HEIGHT
		var ha: float = 1.0 - exp(-HEIGHT_LERP_SPEED * dt)
		_anim_height = lerpf(_anim_height, target_h, ha)
		if absf(_anim_height - target_h) < 0.75:
			_anim_height = target_h
			_is_animating_height = false
		offset_bottom = TOP_MARGIN + _anim_height

	if _is_animating_open:
		var target_o: float = 1.0 if _is_open else 0.0
		var speed: float = OPEN_LERP_SPEED if _is_open else CLOSE_LERP_SPEED
		var oa: float = 1.0 - exp(-speed * dt)
		_anim_open = lerpf(_anim_open, target_o, oa)
		if absf(_anim_open - target_o) < 0.008:
			_anim_open = target_o
			_is_animating_open = false
		_apply_open_visuals()


func bind_audio_director(director: AudioDirector) -> void:
	if _slate_view != null:
		_slate_view.bind_audio_director(director)


func set_chapter_data(chapter: ChapterData, is_active_scene: bool = true, total_chapters: int = 12) -> void:
	if _slate_view != null:
		_slate_view.set_chapter_data(chapter, is_active_scene, total_chapters)


func set_open(open: bool, instant: bool = false) -> void:
	_is_open = open
	if instant:
		_is_animating_open = false
		_anim_open = 1.0 if _is_open else 0.0
		_apply_open_visuals()
		return
	if _is_open:
		visible = true
	_is_animating_open = true


func set_expanded(expanded: bool, instant: bool = false) -> void:
	if _slate_view != null:
		_slate_view.set_expanded(expanded)
	if instant:
		_is_animating_height = false
		_anim_height = EXPANDED_HEIGHT if expanded else COMPACT_HEIGHT
		offset_bottom = TOP_MARGIN + _anim_height


func is_open() -> bool:
	return _is_open


func get_slate_view() -> TranscriptSlateView:
	return _slate_view


func _on_expand_toggled(_expanded: bool) -> void:
	_is_animating_height = true


func _apply_open_visuals() -> void:
	var show_card: bool = _is_open or _is_animating_open or _anim_open > 0.02
	visible = show_card
	modulate = Color(1.0, 1.0, 1.0, clampf(_anim_open, 0.0, 1.0))
	var s: float = lerpf(0.92, 1.0, clampf(_anim_open, 0.0, 1.0))
	scale = Vector2(s, s)
	mouse_filter = Control.MOUSE_FILTER_STOP if _is_open else Control.MOUSE_FILTER_IGNORE
