class_name ShlokaScrollPanel
extends Node3D

signal visibility_changed_panel(opened: bool)
signal scroll_progress_changed(progress: float, active_line_index: int)

const FONT_SANSKRIT_REG_PATH: String = "res://assests/fonts/NotoSerifDevanagari-Regular.ttf"
const FONT_SANSKRIT_BOLD_PATH: String = "res://assests/fonts/NotoSerifDevanagari-Bold.ttf"
const FONT_SERIF_LATIN_REG_PATH: String = "res://assests/fonts/NotoSerif-Regular.ttf"
const FONT_SERIF_LATIN_BOLD_PATH: String = "res://assests/fonts/NotoSerif-Bold.ttf"
const FONT_UI_REG_PATH: String = "res://assests/fonts/NotoSansDevanagariUI-Regular.ttf"
const FONT_UI_BOLD_PATH: String = "res://assests/fonts/NotoSansDevanagariUI-Bold.ttf"
const FONT_SANS_LATIN_REG_PATH: String = "res://assests/fonts/NotoSans-Regular.ttf"
const FONT_SANS_LATIN_BOLD_PATH: String = "res://assests/fonts/NotoSans-Bold.ttf"

const COMPACT_VP_SIZE: Vector2i = Vector2i(1280, 720)
const COMPACT_WORLD_SIZE: Vector2 = Vector2(1.64, 0.922)

const SCROLL_VP_SIZE: Vector2i = Vector2i(1536, 820)
const SCROLL_WORLD_SIZE: Vector2 = Vector2(2.54, 1.356)

const COLOR_NAVY_BG: Color = Color(0.024, 0.062, 0.135, 1.0)
const COLOR_NAVY_CARD: Color = Color(0.036, 0.088, 0.180, 1.0)
const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_CYAN_SOFT: Color = Color(0.68, 0.88, 1.0, 0.95)
const COLOR_GOLD: Color = Color(0.92, 0.75, 0.36, 1.0)
const COLOR_GOLD_DIM: Color = Color(0.70, 0.56, 0.28, 0.75)
const COLOR_CREAM: Color = Color(0.99, 0.95, 0.84, 1.0)
const COLOR_TEXT_LIGHT: Color = Color(0.90, 0.94, 0.99, 0.96)

const COLOR_PARCHMENT_BG: Color = Color(0.935, 0.875, 0.745, 1.0)
const COLOR_PARCHMENT_EDGE: Color = Color(0.845, 0.755, 0.590, 1.0)
const COLOR_PARCHMENT_INK: Color = Color(0.145, 0.085, 0.040, 1.0)
const COLOR_PARCHMENT_MUTED: Color = Color(0.32, 0.21, 0.11, 0.92)
const COLOR_PARCHMENT_SEPIA: Color = Color(0.49, 0.33, 0.16, 1.0)
const COLOR_PARCHMENT_ACTIVE: Color = Color(0.87, 0.69, 0.28, 0.34)
const COLOR_PARCHMENT_ACTIVE_BORDER: Color = Color(0.68, 0.44, 0.12, 0.92)
const COLOR_COMPACT_ACTIVE: Color = Color(0.82, 0.56, 0.10, 0.24)
const COLOR_COMPACT_ACTIVE_BORDER: Color = Color(0.98, 0.80, 0.34, 0.96)

const OPEN_LERP_SPEED: float = 13.5
const CLOSE_LERP_SPEED: float = 17.0
const SCROLL_LERP_SPEED: float = 10.0
const SETTLE_EPS: float = 0.002

@export var open_by_default: bool = false
@export var scroll_mode_default: bool = false
@export var auto_scroll_enabled: bool = false
@export var auto_scroll_speed: float = 0.06
@export var render_priority_override: int = 2

@onready var viewport: SubViewport = $ContentViewport
@onready var display_root: Node3D = $DisplayRoot
@onready var display_quad: MeshInstance3D = $DisplayRoot/DisplayQuad
@onready var frame_backing: MeshInstance3D = $DisplayRoot/FrameBacking
@onready var compact_frame: Node3D = $DisplayRoot/CompactFrame
@onready var compact_top_rail: MeshInstance3D = $DisplayRoot/CompactFrame/TopRail
@onready var compact_bottom_rail: MeshInstance3D = $DisplayRoot/CompactFrame/BottomRail
@onready var scroll_rollers: Node3D = $DisplayRoot/ScrollRollers
@onready var roller_left: Node3D = $DisplayRoot/ScrollRollers/RollerLeft
@onready var roller_right: Node3D = $DisplayRoot/ScrollRollers/RollerRight

var is_open: bool = false
var is_scroll_mode: bool = false
var scroll_progress: float = 0.0
var active_line_index: int = -1

var _title: String = ""
var _sanskrit_text: String = ""
var _citation: String = ""
var _explanation_text: String = ""
var _ref_image_path: String = ""
var _ref_caption: String = "Original PDF Scroll Illustration"
var _has_pending_shloka: bool = false
var _is_ready: bool = false
var _vp_dirty_frames: int = 0
var _scale_cur: float = 0.05
var _scale_target: float = 0.05
var _closing_pending: bool = false
var _scroll_y_cur: float = 0.0
var _scroll_y_target: float = 0.0
var _scroll_lerping: bool = false

var _quad_mesh: QuadMesh = null
var _quad_mat: ShaderMaterial = null
var _backing_mesh: BoxMesh = null
var _rail_mesh: BoxMesh = null

var _ui_root: Control = null
var _compact_panel: PanelContainer = null
var _compact_title_lbl: Label = null
var _compact_badge_lbl: Label = null
var _compact_lines_box: VBoxContainer = null
var _compact_citation_lbl: Label = null
var _compact_explanation_lbl: Label = null
var _compact_progress_track: ColorRect = null
var _compact_progress_fill: ColorRect = null
var _compact_line_panels: Array[PanelContainer] = []
var _compact_line_labels: Array[Label] = []

var _scroll_panel: PanelContainer = null
var _scroll_title_lbl: Label = null
var _scroll_citation_lbl: Label = null
var _scroll_container: ScrollContainer = null
var _scroll_lines_box: VBoxContainer = null
var _scroll_footer_lbl: Label = null
var _scroll_progress_track: ColorRect = null
var _scroll_progress_fill: ColorRect = null
var _scroll_ref_frame: PanelContainer = null
var _scroll_ref_tex: TextureRect = null
var _scroll_ref_caption_lbl: Label = null
var _scroll_line_panels: Array[PanelContainer] = []
var _scroll_line_labels: Array[Label] = []

var _sanskrit_reg: FontVariation = null
var _sanskrit_bold: FontVariation = null
var _ui_reg: FontVariation = null
var _ui_bold: FontVariation = null

var _style_compact_line_idle: StyleBoxFlat = null
var _style_compact_line_active: StyleBoxFlat = null
var _style_scroll_line_idle: StyleBoxFlat = null
var _style_scroll_line_active: StyleBoxFlat = null

static var _font_cache: Dictionary = {}


static func build_sanskrit_font(bold: bool = false) -> FontVariation:
	var key: String = "sanskrit_bold" if bold else "sanskrit_reg"
	if _font_cache.has(key):
		return _font_cache[key] as FontVariation
	var base_path: String = FONT_SANSKRIT_BOLD_PATH if bold else FONT_SANSKRIT_REG_PATH
	var latin_path: String = FONT_SERIF_LATIN_BOLD_PATH if bold else FONT_SERIF_LATIN_REG_PATH
	var fv := _make_font_chain(base_path, latin_path)
	_font_cache[key] = fv
	return fv


static func build_ui_font(bold: bool = false) -> FontVariation:
	var key: String = "ui_bold" if bold else "ui_reg"
	if _font_cache.has(key):
		return _font_cache[key] as FontVariation
	var base_path: String = FONT_UI_BOLD_PATH if bold else FONT_UI_REG_PATH
	var latin_path: String = FONT_SANS_LATIN_BOLD_PATH if bold else FONT_SANS_LATIN_REG_PATH
	var fv := _make_font_chain(base_path, latin_path)
	_font_cache[key] = fv
	return fv


static func build_latin_ui_font(bold: bool = false) -> FontVariation:
	# Pure Latin NotoSans MSDF chain for razor-sharp 3D Label3D text without Devanagari mismatch.
	var key: String = "latin_ui_bold" if bold else "latin_ui_reg"
	if _font_cache.has(key):
		return _font_cache[key] as FontVariation
	var base_path: String = FONT_SANS_LATIN_BOLD_PATH if bold else FONT_SANS_LATIN_REG_PATH
	var fv := FontVariation.new()
	var base_font: Font = load(base_path) as Font
	if base_font != null:
		fv.base_font = base_font
	fv.spacing_glyph = 0
	_font_cache[key] = fv
	return fv


static func _make_font_chain(base_path: String, latin_path: String) -> FontVariation:
	var fv := FontVariation.new()
	var base_font: Font = load(base_path) as Font
	if base_font != null:
		fv.base_font = base_font
	var fallbacks: Array[Font] = []
	if ResourceLoader.exists(latin_path):
		var latin_font: Font = load(latin_path) as Font
		if latin_font != null:
			fallbacks.append(latin_font)
	if ThemeDB.fallback_font != null:
		fallbacks.append(ThemeDB.fallback_font)
	fv.fallbacks = fallbacks
	return fv


func _ready() -> void:
	_sanskrit_reg = build_sanskrit_font(false)
	_sanskrit_bold = build_sanskrit_font(true)
	_ui_reg = build_ui_font(false)
	_ui_bold = build_ui_font(true)

	_init_shared_styles()
	_init_3d_materials()
	_build_ui()

	if not _has_pending_shloka:
		is_scroll_mode = scroll_mode_default
	_is_ready = true

	_apply_mode_geometry()
	_rebuild_content()
	_apply_scroll_visuals(true)

	if open_by_default:
		set_open(true, true)
	else:
		set_open(false, true)


func _process(delta: float) -> void:
	if not _is_ready:
		return

	var dt: float = clampf(delta, 0.0, 0.1)

	# Smooth exponential open/close scale lerp.
	if absf(_scale_cur - _scale_target) > SETTLE_EPS:
		var spd: float = CLOSE_LERP_SPEED if _closing_pending else OPEN_LERP_SPEED
		var w: float = 1.0 - exp(-spd * dt)
		_scale_cur = lerpf(_scale_cur, _scale_target, w)
		if absf(_scale_cur - _scale_target) <= SETTLE_EPS:
			_scale_cur = _scale_target
		display_root.scale = Vector3.ONE * maxf(_scale_cur, 0.005)
	if _closing_pending and _scale_cur <= 0.075:
		_closing_pending = false
		display_root.visible = false
		visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		visibility_changed_panel.emit(false)

	# Smooth exponential scroll lerp for parchment ScrollContainer.
	if _scroll_lerping and _scroll_container != null:
		var sw: float = 1.0 - exp(-SCROLL_LERP_SPEED * dt)
		_scroll_y_cur = lerpf(_scroll_y_cur, _scroll_y_target, sw)
		if absf(_scroll_y_cur - _scroll_y_target) <= 0.5:
			_scroll_y_cur = _scroll_y_target
			_scroll_lerping = false
		_scroll_container.scroll_vertical = int(round(_scroll_y_cur))
		_mark_viewport_dirty(2)

	if is_open and is_scroll_mode and auto_scroll_enabled and not _scroll_line_panels.is_empty():
		var next_p: float = clampf(scroll_progress + auto_scroll_speed * dt, 0.0, 1.0)
		if next_p >= 1.0:
			next_p = 1.0
			auto_scroll_enabled = false
		var line_idx: int = clampi(int(floor(next_p * float(_scroll_line_panels.size()))), 0, _scroll_line_panels.size() - 1)
		set_scroll_progress(next_p, line_idx)

	if _vp_dirty_frames > 0:
		_vp_dirty_frames -= 1
		if _vp_dirty_frames == 0 and not auto_scroll_enabled and not _scroll_lerping:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_shloka(
	title: String,
	sanskrit_text: String,
	citation: String,
	explanation_text: String,
	scroll_mode: bool = false,
	ref_image_path: String = ""
) -> void:
	_title = title
	_sanskrit_text = sanskrit_text
	_citation = citation
	_explanation_text = explanation_text
	is_scroll_mode = scroll_mode
	_ref_image_path = ref_image_path
	_has_pending_shloka = true
	scroll_progress = 0.0
	active_line_index = -1

	if _is_ready:
		_apply_mode_geometry()
		_rebuild_content()
		_apply_scroll_visuals(true)
		_mark_viewport_dirty(4)


func set_reference_image(image_path: String, caption: String = "Original PDF Scroll Illustration") -> void:
	_ref_image_path = image_path
	_ref_caption = caption
	if _is_ready:
		_update_reference_image()
		_mark_viewport_dirty(3)


func set_scroll_progress(progress: float, active_line: int = -1) -> void:
	var clamped: float = clampf(progress, 0.0, 1.0)
	var line_count: int = get_line_count()
	var resolved_line: int = active_line
	if resolved_line >= line_count:
		resolved_line = line_count - 1
	if is_equal_approx(clamped, scroll_progress) and resolved_line == active_line_index:
		return
	scroll_progress = clamped
	active_line_index = resolved_line
	if _is_ready:
		_apply_scroll_visuals(false)
		_mark_viewport_dirty(4)
	scroll_progress_changed.emit(scroll_progress, active_line_index)


func set_auto_scroll(enabled: bool, speed: float = 0.06) -> void:
	auto_scroll_enabled = enabled
	auto_scroll_speed = maxf(speed, 0.005)
	if enabled and is_open and is_scroll_mode:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func show_panel(instant: bool = false) -> void:
	set_open(true, instant)


func hide_panel(instant: bool = false) -> void:
	set_open(false, instant)


func toggle_open() -> bool:
	set_open(not is_open)
	return is_open


func set_open(open: bool, instant: bool = false) -> void:
	is_open = open
	if not _is_ready:
		return

	if instant:
		_closing_pending = false
		_scale_cur = 1.0 if is_open else 0.05
		_scale_target = _scale_cur
		display_root.visible = is_open
		visible = is_open
		display_root.scale = Vector3.ONE * _scale_cur
		if is_open:
			_mark_viewport_dirty(4)
		else:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		visibility_changed_panel.emit(is_open)
		return

	if is_open:
		_closing_pending = false
		visible = true
		display_root.visible = true
		if _scale_cur < 0.06 or _scale_cur > 0.94:
			_scale_cur = 0.08
		_scale_target = 1.0
		display_root.scale = Vector3.ONE * _scale_cur
		_mark_viewport_dirty(6)
		visibility_changed_panel.emit(true)
	else:
		_closing_pending = true
		_scale_target = 0.05


func get_line_count() -> int:
	if is_scroll_mode:
		return _scroll_line_panels.size()
	return _compact_line_panels.size()


func get_panel_size() -> Vector2:
	return SCROLL_WORLD_SIZE if is_scroll_mode else COMPACT_WORLD_SIZE


func _mark_viewport_dirty(frames: int = 3) -> void:
	if not is_open and frames > 0:
		return
	_vp_dirty_frames = maxi(_vp_dirty_frames, frames)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _init_shared_styles() -> void:
	_style_compact_line_idle = StyleBoxFlat.new()
	_style_compact_line_idle.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_compact_line_idle.border_width_left = 4
	_style_compact_line_idle.border_color = Color(0.92, 0.75, 0.36, 0.28)
	_style_compact_line_idle.content_margin_left = 18
	_style_compact_line_idle.content_margin_right = 14
	_style_compact_line_idle.content_margin_top = 4
	_style_compact_line_idle.content_margin_bottom = 4
	_style_compact_line_idle.corner_radius_top_right = 6
	_style_compact_line_idle.corner_radius_bottom_right = 6

	_style_compact_line_active = _style_compact_line_idle.duplicate() as StyleBoxFlat
	_style_compact_line_active.bg_color = COLOR_COMPACT_ACTIVE
	_style_compact_line_active.border_width_left = 6
	_style_compact_line_active.border_color = COLOR_COMPACT_ACTIVE_BORDER

	_style_scroll_line_idle = StyleBoxFlat.new()
	_style_scroll_line_idle.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_scroll_line_idle.border_width_left = 0
	_style_scroll_line_idle.content_margin_left = 14
	_style_scroll_line_idle.content_margin_right = 14
	_style_scroll_line_idle.content_margin_top = 5
	_style_scroll_line_idle.content_margin_bottom = 5
	_style_scroll_line_idle.corner_radius_top_left = 6
	_style_scroll_line_idle.corner_radius_top_right = 6
	_style_scroll_line_idle.corner_radius_bottom_left = 6
	_style_scroll_line_idle.corner_radius_bottom_right = 6

	_style_scroll_line_active = _style_scroll_line_idle.duplicate() as StyleBoxFlat
	_style_scroll_line_active.bg_color = COLOR_PARCHMENT_ACTIVE
	_style_scroll_line_active.border_width_left = 5
	_style_scroll_line_active.border_color = COLOR_PARCHMENT_ACTIVE_BORDER


func _init_3d_materials() -> void:
	_quad_mesh = QuadMesh.new()
	_quad_mesh.size = COMPACT_WORLD_SIZE
	_quad_mat = ShaderMaterial.new()
	_quad_mat.shader = load("res://shaders/ui_panel_aa.gdshader") as Shader
	_quad_mat.render_priority = render_priority_override
	_quad_mat.set_shader_parameter("panel_tex", viewport.get_texture())
	_quad_mat.set_shader_parameter("tint", Color.WHITE)
	display_quad.mesh = _quad_mesh
	display_quad.material_override = _quad_mat
	display_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_backing_mesh = BoxMesh.new()
	var mat_back := StandardMaterial3D.new()
	mat_back.albedo_color = Color(0.025, 0.055, 0.115, 1.0)
	mat_back.metallic = 0.25
	mat_back.roughness = 0.55
	frame_backing.mesh = _backing_mesh
	frame_backing.material_override = mat_back
	frame_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat_gold := StandardMaterial3D.new()
	mat_gold.albedo_color = Color(0.84, 0.66, 0.30, 1.0)
	mat_gold.metallic = 0.85
	mat_gold.roughness = 0.28

	_rail_mesh = BoxMesh.new()
	compact_top_rail.mesh = _rail_mesh
	compact_top_rail.material_override = mat_gold
	compact_top_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	compact_bottom_rail.mesh = _rail_mesh
	compact_bottom_rail.material_override = mat_gold
	compact_bottom_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat_wood := StandardMaterial3D.new()
	mat_wood.albedo_color = Color(0.30, 0.17, 0.08, 1.0)
	mat_wood.metallic = 0.08
	mat_wood.roughness = 0.42

	for roller in [roller_left, roller_right]:
		var shaft: MeshInstance3D = roller.get_node_or_null("Shaft") as MeshInstance3D
		if shaft != null:
			shaft.material_override = mat_wood
			shaft.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for child in roller.get_children():
			if child != shaft and child is MeshInstance3D:
				(child as MeshInstance3D).material_override = mat_gold
				(child as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _apply_mode_geometry() -> void:
	var target_vp: Vector2i = SCROLL_VP_SIZE if is_scroll_mode else COMPACT_VP_SIZE
	var target_size: Vector2 = SCROLL_WORLD_SIZE if is_scroll_mode else COMPACT_WORLD_SIZE
	var render_vp := Vector2i(int(round(float(target_vp.x) * 1.5)), int(round(float(target_vp.y) * 1.5)))

	if viewport.size != render_vp:
		viewport.size = render_vp
	viewport.size_2d_override = target_vp
	viewport.size_2d_override_stretch = true
	if _quad_mat != null:
		_quad_mat.set_shader_parameter("panel_tex", viewport.get_texture())

	_quad_mesh.size = target_size
	display_quad.position = Vector3(0.0, 0.0, 0.0)

	_backing_mesh.size = Vector3(target_size.x + 0.036, target_size.y + 0.036, 0.022)
	frame_backing.position = Vector3(0.0, 0.0, -0.014)

	compact_frame.visible = not is_scroll_mode
	scroll_rollers.visible = is_scroll_mode

	if is_scroll_mode:
		var half_x: float = target_size.x * 0.5 + 0.044
		roller_left.position = Vector3(-half_x, 0.0, 0.018)
		roller_right.position = Vector3(half_x, 0.0, 0.018)
		var height_scale: float = (target_size.y + 0.14) / 1.38
		roller_left.scale = Vector3(1.0, height_scale, 1.0)
		roller_right.scale = Vector3(1.0, height_scale, 1.0)
	else:
		_rail_mesh.size = Vector3(target_size.x + 0.06, 0.016, 0.032)
		compact_top_rail.position = Vector3(0.0, target_size.y * 0.5 + 0.012, -0.004)
		compact_bottom_rail.position = Vector3(0.0, -target_size.y * 0.5 - 0.012, -0.004)

	if _compact_panel != null:
		_compact_panel.visible = not is_scroll_mode
	if _scroll_panel != null:
		_scroll_panel.visible = is_scroll_mode


func _build_ui() -> void:
	_ui_root = Control.new()
	_ui_root.name = "UIRoot"
	_ui_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	viewport.add_child(_ui_root)

	_build_compact_ui(_ui_root)
	_build_scroll_ui(_ui_root)


func _build_compact_ui(parent: Control) -> void:
	_compact_panel = PanelContainer.new()
	_compact_panel.name = "CompactPanel"
	_compact_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = COLOR_NAVY_BG
	bg.border_width_left = 4
	bg.border_width_top = 6
	bg.border_width_right = 4
	bg.border_width_bottom = 6
	bg.border_color = COLOR_GOLD
	bg.content_margin_left = 46
	bg.content_margin_top = 34
	bg.content_margin_right = 46
	bg.content_margin_bottom = 38
	_compact_panel.add_theme_stylebox_override("panel", bg)
	parent.add_child(_compact_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 16)
	_compact_panel.add_child(main_vbox)

	# Header bar
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 16)
	main_vbox.add_child(header_row)

	var cyan_pip := ColorRect.new()
	cyan_pip.color = COLOR_CYAN
	cyan_pip.custom_minimum_size = Vector2(6, 30)
	header_row.add_child(cyan_pip)

	_compact_title_lbl = Label.new()
	_compact_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_compact_title_lbl.add_theme_font_override("font", _ui_bold)
	_compact_title_lbl.add_theme_font_size_override("font_size", 32)
	_compact_title_lbl.add_theme_color_override("font_color", COLOR_CYAN)
	header_row.add_child(_compact_title_lbl)

	var badge_box := PanelContainer.new()
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(0.14, 0.11, 0.04, 0.95)
	badge_style.border_width_left = 2
	badge_style.border_width_top = 2
	badge_style.border_width_right = 2
	badge_style.border_width_bottom = 2
	badge_style.border_color = COLOR_GOLD
	badge_style.corner_radius_top_left = 6
	badge_style.corner_radius_top_right = 6
	badge_style.corner_radius_bottom_left = 6
	badge_style.corner_radius_bottom_right = 6
	badge_style.content_margin_left = 16
	badge_style.content_margin_right = 16
	badge_style.content_margin_top = 4
	badge_style.content_margin_bottom = 4
	badge_box.add_theme_stylebox_override("panel", badge_style)
	header_row.add_child(badge_box)

	_compact_badge_lbl = Label.new()
	_compact_badge_lbl.text = "SHLOKA"
	_compact_badge_lbl.add_theme_font_override("font", _ui_bold)
	_compact_badge_lbl.add_theme_font_size_override("font_size", 22)
	_compact_badge_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	badge_box.add_child(_compact_badge_lbl)

	var rule_top := ColorRect.new()
	rule_top.color = COLOR_GOLD_DIM
	rule_top.custom_minimum_size = Vector2(0, 2)
	main_vbox.add_child(rule_top)

	# Sanskrit shloka area
	var shloka_card := PanelContainer.new()
	shloka_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var sc_style := StyleBoxFlat.new()
	sc_style.bg_color = COLOR_NAVY_CARD
	sc_style.border_width_left = 1
	sc_style.border_width_top = 1
	sc_style.border_width_right = 1
	sc_style.border_width_bottom = 1
	sc_style.border_color = Color(0.28, 0.72, 0.90, 0.28)
	sc_style.corner_radius_top_left = 10
	sc_style.corner_radius_top_right = 10
	sc_style.corner_radius_bottom_left = 10
	sc_style.corner_radius_bottom_right = 10
	sc_style.content_margin_left = 28
	sc_style.content_margin_top = 20
	sc_style.content_margin_right = 28
	sc_style.content_margin_bottom = 18
	shloka_card.add_theme_stylebox_override("panel", sc_style)
	main_vbox.add_child(shloka_card)

	var shloka_vbox := VBoxContainer.new()
	shloka_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	shloka_vbox.add_theme_constant_override("separation", 10)
	shloka_card.add_child(shloka_vbox)

	_compact_lines_box = VBoxContainer.new()
	_compact_lines_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_compact_lines_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_compact_lines_box.add_theme_constant_override("separation", 6)
	shloka_vbox.add_child(_compact_lines_box)

	_compact_citation_lbl = Label.new()
	_compact_citation_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_compact_citation_lbl.add_theme_font_override("font", _sanskrit_bold)
	_compact_citation_lbl.add_theme_font_size_override("font_size", 30)
	_compact_citation_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	shloka_vbox.add_child(_compact_citation_lbl)

	# Explanation strip
	_compact_explanation_lbl = Label.new()
	_compact_explanation_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_compact_explanation_lbl.add_theme_font_override("font", _ui_reg)
	_compact_explanation_lbl.add_theme_font_size_override("font_size", 28)
	_compact_explanation_lbl.add_theme_color_override("font_color", COLOR_TEXT_LIGHT)
	_compact_explanation_lbl.add_theme_constant_override("line_spacing", 6)
	main_vbox.add_child(_compact_explanation_lbl)

	var compact_bar_spacer := Control.new()
	compact_bar_spacer.custom_minimum_size = Vector2(0, 6)
	main_vbox.add_child(compact_bar_spacer)

	# Bottom progress meter
	_compact_progress_track = ColorRect.new()
	_compact_progress_track.color = Color(0.14, 0.24, 0.38, 1.0)
	_compact_progress_track.custom_minimum_size = Vector2(0, 12)
	main_vbox.add_child(_compact_progress_track)

	_compact_progress_fill = ColorRect.new()
	_compact_progress_fill.color = COLOR_CYAN
	_compact_progress_fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_compact_progress_fill.anchor_right = 0.0
	_compact_progress_track.add_child(_compact_progress_fill)


func _build_scroll_ui(parent: Control) -> void:
	_scroll_panel = PanelContainer.new()
	_scroll_panel.name = "ScrollPanel"
	_scroll_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var outer := StyleBoxFlat.new()
	outer.bg_color = COLOR_NAVY_BG
	outer.border_width_left = 4
	outer.border_width_top = 6
	outer.border_width_right = 4
	outer.border_width_bottom = 6
	outer.border_color = COLOR_GOLD
	outer.content_margin_left = 34
	outer.content_margin_top = 26
	outer.content_margin_right = 34
	outer.content_margin_bottom = 30
	_scroll_panel.add_theme_stylebox_override("panel", outer)
	parent.add_child(_scroll_panel)

	var main_vbox := VBoxContainer.new()
	main_vbox.add_theme_constant_override("separation", 14)
	_scroll_panel.add_child(main_vbox)

	# Header strip
	var header_row := HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 16)
	main_vbox.add_child(header_row)

	var cyan_pip := ColorRect.new()
	cyan_pip.color = COLOR_CYAN
	cyan_pip.custom_minimum_size = Vector2(7, 32)
	header_row.add_child(cyan_pip)

	_scroll_title_lbl = Label.new()
	_scroll_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_title_lbl.add_theme_font_override("font", _ui_bold)
	_scroll_title_lbl.add_theme_font_size_override("font_size", 32)
	_scroll_title_lbl.add_theme_color_override("font_color", COLOR_CYAN)
	header_row.add_child(_scroll_title_lbl)

	_scroll_citation_lbl = Label.new()
	_scroll_citation_lbl.add_theme_font_override("font", _sanskrit_bold)
	_scroll_citation_lbl.add_theme_font_size_override("font_size", 30)
	_scroll_citation_lbl.add_theme_color_override("font_color", COLOR_GOLD)
	header_row.add_child(_scroll_citation_lbl)

	# Body row: Parchment manuscript (left) + optional PDF ref slot (right)
	var body_row := HBoxContainer.new()
	body_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_row.add_theme_constant_override("separation", 22)
	main_vbox.add_child(body_row)

	var parchment := PanelContainer.new()
	parchment.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parchment.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var p_style := StyleBoxFlat.new()
	p_style.bg_color = COLOR_PARCHMENT_BG
	p_style.border_width_left = 10
	p_style.border_width_top = 8
	p_style.border_width_right = 10
	p_style.border_width_bottom = 8
	p_style.border_color = COLOR_PARCHMENT_EDGE
	p_style.corner_radius_top_left = 8
	p_style.corner_radius_top_right = 8
	p_style.corner_radius_bottom_left = 8
	p_style.corner_radius_bottom_right = 8
	p_style.content_margin_left = 20
	p_style.content_margin_top = 14
	p_style.content_margin_right = 20
	p_style.content_margin_bottom = 14
	parchment.add_theme_stylebox_override("panel", p_style)
	body_row.add_child(parchment)

	var ink_border := PanelContainer.new()
	ink_border.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ink_border.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var ib_style := StyleBoxFlat.new()
	ib_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ib_style.border_width_left = 2
	ib_style.border_width_top = 2
	ib_style.border_width_right = 2
	ib_style.border_width_bottom = 2
	ib_style.border_color = COLOR_PARCHMENT_SEPIA
	ib_style.corner_radius_top_left = 4
	ib_style.corner_radius_top_right = 4
	ib_style.corner_radius_bottom_left = 4
	ib_style.corner_radius_bottom_right = 4
	ib_style.content_margin_left = 22
	ib_style.content_margin_top = 14
	ib_style.content_margin_right = 18
	ib_style.content_margin_bottom = 12
	ink_border.add_theme_stylebox_override("panel", ib_style)
	parchment.add_child(ink_border)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ink_border.add_child(_scroll_container)

	_scroll_lines_box = VBoxContainer.new()
	_scroll_lines_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_lines_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_lines_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_scroll_lines_box.add_theme_constant_override("separation", 9)
	_scroll_container.add_child(_scroll_lines_box)

	# Optional PDF reference thumbnail column
	_scroll_ref_frame = PanelContainer.new()
	_scroll_ref_frame.custom_minimum_size = Vector2(330, 0)
	_scroll_ref_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var rf_style := StyleBoxFlat.new()
	rf_style.bg_color = COLOR_NAVY_CARD
	rf_style.border_width_left = 2
	rf_style.border_width_top = 2
	rf_style.border_width_right = 2
	rf_style.border_width_bottom = 2
	rf_style.border_color = COLOR_GOLD_DIM
	rf_style.corner_radius_top_left = 8
	rf_style.corner_radius_top_right = 8
	rf_style.corner_radius_bottom_left = 8
	rf_style.corner_radius_bottom_right = 8
	rf_style.content_margin_left = 14
	rf_style.content_margin_top = 14
	rf_style.content_margin_right = 14
	rf_style.content_margin_bottom = 22
	_scroll_ref_frame.add_theme_stylebox_override("panel", rf_style)
	body_row.add_child(_scroll_ref_frame)

	var ref_vbox := VBoxContainer.new()
	ref_vbox.add_theme_constant_override("separation", 10)
	_scroll_ref_frame.add_child(ref_vbox)

	var ref_tag := Label.new()
	ref_tag.text = "REFERENCE ARCHIVE"
	ref_tag.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ref_tag.add_theme_font_override("font", _ui_bold)
	ref_tag.add_theme_font_size_override("font_size", 19)
	ref_tag.add_theme_color_override("font_color", COLOR_GOLD)
	ref_vbox.add_child(ref_tag)

	_scroll_ref_tex = TextureRect.new()
	_scroll_ref_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_scroll_ref_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_scroll_ref_tex.custom_minimum_size = Vector2(302, 200)
	_scroll_ref_tex.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ref_vbox.add_child(_scroll_ref_tex)

	_scroll_ref_caption_lbl = Label.new()
	_scroll_ref_caption_lbl.text = _ref_caption
	_scroll_ref_caption_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_scroll_ref_caption_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll_ref_caption_lbl.add_theme_font_override("font", _ui_reg)
	_scroll_ref_caption_lbl.add_theme_font_size_override("font_size", 19)
	_scroll_ref_caption_lbl.add_theme_color_override("font_color", COLOR_CYAN_SOFT)
	ref_vbox.add_child(_scroll_ref_caption_lbl)

	var ref_note := Label.new()
	ref_note.text = "Typeset verbatim text\ndisplayed on left"
	ref_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ref_note.add_theme_font_override("font", _ui_reg)
	ref_note.add_theme_font_size_override("font_size", 16)
	ref_note.add_theme_color_override("font_color", COLOR_GOLD_DIM)
	ref_vbox.add_child(ref_note)

	# Footer narration/caption + progress bar
	_scroll_footer_lbl = Label.new()
	_scroll_footer_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_scroll_footer_lbl.add_theme_font_override("font", _ui_reg)
	_scroll_footer_lbl.add_theme_font_size_override("font_size", 23)
	_scroll_footer_lbl.add_theme_color_override("font_color", COLOR_TEXT_LIGHT)
	_scroll_footer_lbl.add_theme_constant_override("line_spacing", 4)
	main_vbox.add_child(_scroll_footer_lbl)

	var scroll_bar_spacer := Control.new()
	scroll_bar_spacer.custom_minimum_size = Vector2(0, 6)
	main_vbox.add_child(scroll_bar_spacer)

	_scroll_progress_track = ColorRect.new()
	_scroll_progress_track.color = Color(0.14, 0.24, 0.38, 1.0)
	_scroll_progress_track.custom_minimum_size = Vector2(0, 12)
	main_vbox.add_child(_scroll_progress_track)

	_scroll_progress_fill = ColorRect.new()
	_scroll_progress_fill.color = COLOR_GOLD
	_scroll_progress_fill.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	_scroll_progress_fill.anchor_right = 0.0
	_scroll_progress_track.add_child(_scroll_progress_fill)


func _rebuild_content() -> void:
	var lines: PackedStringArray = _split_non_empty_lines(_sanskrit_text)

	if is_scroll_mode:
		_scroll_title_lbl.text = _title
		_scroll_citation_lbl.text = _citation
		_scroll_citation_lbl.visible = not _citation.is_empty()
		_scroll_footer_lbl.text = _explanation_text
		_scroll_footer_lbl.visible = not _explanation_text.is_empty()

		_clear_children(_scroll_lines_box)
		_scroll_line_panels.clear()
		_scroll_line_labels.clear()

		var scroll_font_size: int = 28 if lines.size() >= 7 else 32
		for line in lines:
			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_stylebox_override("panel", _style_scroll_line_idle)
			var lbl := Label.new()
			lbl.text = line
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_override("font", _sanskrit_reg)
			lbl.add_theme_font_size_override("font_size", scroll_font_size)
			lbl.add_theme_color_override("font_color", COLOR_PARCHMENT_INK)
			lbl.add_theme_constant_override("line_spacing", 3)
			row.add_child(lbl)
			_scroll_lines_box.add_child(row)
			_scroll_line_panels.append(row)
			_scroll_line_labels.append(lbl)

		_update_reference_image()
	else:
		_compact_title_lbl.text = _title
		_compact_badge_lbl.text = "SHLOKA"
		_compact_citation_lbl.text = _citation
		_compact_citation_lbl.visible = not _citation.is_empty()
		_compact_explanation_lbl.text = _explanation_text
		_compact_explanation_lbl.visible = not _explanation_text.is_empty()

		_clear_children(_compact_lines_box)
		_compact_line_panels.clear()
		_compact_line_labels.clear()

		var compact_font_size: int = 52 if lines.size() <= 3 else (42 if lines.size() <= 5 else 34)
		for line in lines:
			var row := PanelContainer.new()
			row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_theme_stylebox_override("panel", _style_compact_line_idle)
			var lbl := Label.new()
			lbl.text = line
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_font_override("font", _sanskrit_reg)
			lbl.add_theme_font_size_override("font_size", compact_font_size)
			lbl.add_theme_color_override("font_color", COLOR_CREAM)
			lbl.add_theme_constant_override("line_spacing", 6)
			row.add_child(lbl)
			_compact_lines_box.add_child(row)
			_compact_line_panels.append(row)
			_compact_line_labels.append(lbl)


func _update_reference_image() -> void:
	if _scroll_ref_frame == null or _scroll_ref_tex == null:
		return
	var tex: Texture2D = null
	if not _ref_image_path.is_empty() and ResourceLoader.exists(_ref_image_path):
		tex = load(_ref_image_path) as Texture2D
	_scroll_ref_frame.visible = tex != null
	_scroll_ref_tex.texture = tex
	if _scroll_ref_caption_lbl != null:
		_scroll_ref_caption_lbl.text = _ref_caption


func _apply_scroll_visuals(instant: bool) -> void:
	if is_scroll_mode:
		_scroll_progress_fill.anchor_right = scroll_progress
		for i in _scroll_line_panels.size():
			var is_active: bool = (i == active_line_index)
			_scroll_line_panels[i].add_theme_stylebox_override(
				"panel",
				_style_scroll_line_active if is_active else _style_scroll_line_idle
			)
			_scroll_line_labels[i].add_theme_font_override(
				"font",
				_sanskrit_bold if is_active else _sanskrit_reg
			)
			if is_active:
				_scroll_line_labels[i].add_theme_color_override("font_color", Color(0.11, 0.05, 0.01, 1.0))
			elif active_line_index >= 0 and i < active_line_index:
				_scroll_line_labels[i].add_theme_color_override("font_color", COLOR_PARCHMENT_MUTED)
			else:
				_scroll_line_labels[i].add_theme_color_override("font_color", COLOR_PARCHMENT_INK)

		var vbar: VScrollBar = _scroll_container.get_v_scroll_bar()
		if vbar != null:
			var max_scroll: float = maxf(vbar.max_value - vbar.page, 0.0)
			var target_y: float = max_scroll * scroll_progress
			_scroll_y_target = target_y
			if instant or max_scroll <= 1.0:
				_scroll_y_cur = target_y
				_scroll_lerping = false
				_scroll_container.scroll_vertical = int(round(target_y))
			else:
				_scroll_lerping = true
	else:
		_compact_progress_fill.anchor_right = scroll_progress
		for i in _compact_line_panels.size():
			var is_active: bool = (i == active_line_index)
			_compact_line_panels[i].add_theme_stylebox_override(
				"panel",
				_style_compact_line_active if is_active else _style_compact_line_idle
			)
			_compact_line_labels[i].add_theme_font_override(
				"font",
				_sanskrit_bold if is_active else _sanskrit_reg
			)
			_compact_line_labels[i].add_theme_color_override(
				"font_color",
				Color(1.0, 0.90, 0.56, 1.0) if is_active else COLOR_CREAM
			)


func _split_non_empty_lines(raw: String) -> PackedStringArray:
	var result := PackedStringArray()
	for part in raw.split("\n"):
		var trimmed: String = part.strip_edges()
		if not trimmed.is_empty():
			result.append(trimmed)
	return result


func _clear_children(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()
