class_name SummaryTablePanel
extends Node3D

signal layer_selected(index: int)
signal row_hover_changed(index: int)
signal haptic_requested(amplitude: float, duration_sec: float)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")

const VP_SIZE: Vector2i = Vector2i(1440, 820)
const WORLD_SIZE: Vector2 = Vector2(1.94, 1.105)

const PAD_X: float = 34.0
const INNER_W: float = 1372.0 # 1440 - 34 * 2
const HEADER_Y: float = 24.0
const HEADER_H: float = 58.0
const DIVIDER_Y: float = 90.0
const COL_HDR_Y: float = 104.0
const COL_HDR_H: float = 48.0
const TABLE_TOP_Y: float = 160.0
const ROW_H: float = 78.0
const ROW_GAP: float = 8.0
const FOOTER_Y: float = 766.0

const COL_LAYER_W: float = 310.0
const COL_THICK_X: float = 310.0
const COL_THICK_W: float = 190.0
const COL_DIS_X: float = 500.0
const COL_DIS_W: float = 800.0
const COL_ACT_X: float = 1300.0
const COL_ACT_W: float = 72.0

const COLOR_NAVY_BG: Color = Color(0.020, 0.052, 0.118, 1.0)
const COLOR_ROW_EVEN: Color = Color(0.032, 0.078, 0.162, 1.0)
const COLOR_ROW_ODD: Color = Color(0.042, 0.098, 0.194, 1.0)
const COLOR_ROW_ACTIVE: Color = Color(0.115, 0.215, 0.340, 1.0)
const COLOR_ROW_ALL_LIT: Color = Color(0.062, 0.148, 0.255, 1.0)
const COLOR_ROW_HOVER: Color = Color(0.072, 0.180, 0.320, 1.0)
const COLOR_GOLD: Color = Color(0.95, 0.78, 0.34, 1.0)
const COLOR_GOLD_DIM: Color = Color(0.70, 0.56, 0.28, 0.78)
const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_TEXT_LIGHT: Color = Color(0.96, 0.98, 1.0, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.74, 0.86, 0.98, 0.92)
const COLOR_BORDER_IDLE: Color = Color(0.24, 0.52, 0.74, 0.45)

const LAYER_SWATCH_COLORS: Array[Color] = [
	Color(0.24, 0.92, 0.90, 1.0), # 1 Avabhasini
	Color(0.96, 0.42, 0.36, 1.0), # 2 Lohita
	Color(0.88, 0.94, 1.00, 1.0), # 3 Shweta
	Color(0.98, 0.56, 0.24, 1.0), # 4 Tamra
	Color(1.00, 0.84, 0.26, 1.0), # 5 Vedini
	Color(0.94, 0.46, 0.56, 1.0), # 6 Rohini
	Color(0.88, 0.58, 0.30, 1.0), # 7 Mamsadhara
]

# Exact verbatim PDF Scene 12 summary table rows.
const PDF_SUMMARY_ROWS: Array[Dictionary] = [
	{"layer": "Avabhasini", "thickness": "1/18", "diseases": "Sidhma, Padmakantaka"},
	{"layer": "Lohita", "thickness": "1/16", "diseases": "Tilakalaka, Nyaccha, Vyanga"},
	{"layer": "Shweta", "thickness": "1/12", "diseases": "Charmadala, Ajagallika, Mashaka"},
	{"layer": "Tamra", "thickness": "1/8", "diseases": "Kilasa, Kushtha"},
	{"layer": "Vedini", "thickness": "1/5", "diseases": "Kushtha, Visarpa"},
	{"layer": "Rohini", "thickness": "1 Vrihi", "diseases": "Granthi, Apachi, Arbuda, Shlipada, Galaganda"},
	{"layer": "Mamsadhara", "thickness": "2 Vrihi", "diseases": "Bhagandara, Vidradhi, Arsha"},
]

const ROW_LERP_SPEED: float = 12.0
const COLOR_EPS: float = 0.004


static func _color_close(a: Color, b: Color) -> bool:
	return absf(a.r - b.r) <= COLOR_EPS and absf(a.g - b.g) <= COLOR_EPS and absf(a.b - b.b) <= COLOR_EPS and absf(a.a - b.a) <= COLOR_EPS

@export var render_priority_override: int = 2

@onready var viewport: SubViewport = $ContentViewport
@onready var display_root: Node3D = $DisplayRoot
@onready var display_quad: MeshInstance3D = $DisplayRoot/DisplayQuad
@onready var frame_backing: MeshInstance3D = $DisplayRoot/FrameBacking
@onready var top_rail: MeshInstance3D = $DisplayRoot/TopRail
@onready var bottom_rail: MeshInstance3D = $DisplayRoot/BottomRail
@onready var hit_areas_root: Node3D = $DisplayRoot/RowHitAreas

var _rows: Array[Dictionary] = []
var _active_layer: int = -1
var _all_lit_mode: bool = false
var _hovered_row: int = -1
var _is_ready: bool = false
var _vp_dirty_frames: int = 0

var _ui_font_reg: FontVariation = null
var _ui_font_bold: FontVariation = null

var _row_panels: Array[Panel] = []
var _row_styles: Array[StyleBoxFlat] = []
var _row_target_bg: Array[Color] = []
var _row_target_border: Array[Color] = []
var _row_target_border_left: Array[float] = []
var _row_border_left_cur: Array[float] = []
var _row_target_pill_bg: Array[Color] = []
var _row_target_pill_border: Array[Color] = []
var _row_target_thick_col: Array[Color] = []
var _row_target_idx_col: Array[Color] = []
var _row_target_arrow_col: Array[Color] = []
var _row_styles_animating: bool = false
var _row_idx_labels: Array[Label] = []
var _row_name_labels: Array[Label] = []
var _row_thick_pills: Array[Panel] = []
var _row_thick_styles: Array[StyleBoxFlat] = []
var _row_thick_labels: Array[Label] = []
var _row_dis_labels: Array[Label] = []
var _row_arrow_labels: Array[Label] = []
var _row_swatches: Array[ColorRect] = []
var _row_hit_areas: Array[Area3D] = []
var _title_lbl: Label = null
var _badge_lbl: Label = null


func _ready() -> void:
	_ui_font_reg = ShlokaScrollPanel.build_ui_font(false)
	_ui_font_bold = ShlokaScrollPanel.build_ui_font(true)
	if _rows.is_empty():
		for item: Dictionary in PDF_SUMMARY_ROWS:
			_rows.append(item.duplicate())

	_init_3d_frame()
	_build_ui()
	_build_hit_areas()
	_is_ready = true
	_populate_rows()
	_refresh_row_styles(true)
	_mark_viewport_dirty(4)


func _process(delta: float) -> void:
	if not _is_ready:
		return
	if _row_styles_animating and visible:
		var dt: float = clampf(delta, 0.0, 0.1)
		var w: float = 1.0 - exp(-ROW_LERP_SPEED * dt)
		var still_dirty: bool = false
		for i: int in _row_styles.size():
			var rs: StyleBoxFlat = _row_styles[i]
			var ps: StyleBoxFlat = _row_thick_styles[i]
			if not _color_close(rs.bg_color, _row_target_bg[i]):
				rs.bg_color = rs.bg_color.lerp(_row_target_bg[i], w)
				still_dirty = true
			else:
				rs.bg_color = _row_target_bg[i]
			if not _color_close(rs.border_color, _row_target_border[i]):
				rs.border_color = rs.border_color.lerp(_row_target_border[i], w)
				still_dirty = true
			else:
				rs.border_color = _row_target_border[i]
			if absf(_row_border_left_cur[i] - _row_target_border_left[i]) > 0.08:
				_row_border_left_cur[i] = lerpf(_row_border_left_cur[i], _row_target_border_left[i], w)
				rs.border_width_left = int(round(_row_border_left_cur[i]))
				still_dirty = true
			else:
				_row_border_left_cur[i] = _row_target_border_left[i]
				rs.border_width_left = int(round(_row_target_border_left[i]))
			if not _color_close(ps.bg_color, _row_target_pill_bg[i]):
				ps.bg_color = ps.bg_color.lerp(_row_target_pill_bg[i], w)
				still_dirty = true
			else:
				ps.bg_color = _row_target_pill_bg[i]
			if not _color_close(ps.border_color, _row_target_pill_border[i]):
				ps.border_color = ps.border_color.lerp(_row_target_pill_border[i], w)
				still_dirty = true
			else:
				ps.border_color = _row_target_pill_border[i]
			var cur_tc: Color = _row_thick_labels[i].get_theme_color("font_color")
			if not _color_close(cur_tc, _row_target_thick_col[i]):
				_row_thick_labels[i].add_theme_color_override("font_color", cur_tc.lerp(_row_target_thick_col[i], w))
				still_dirty = true
			else:
				_row_thick_labels[i].add_theme_color_override("font_color", _row_target_thick_col[i])
			var cur_ic: Color = _row_idx_labels[i].get_theme_color("font_color")
			if not _color_close(cur_ic, _row_target_idx_col[i]):
				_row_idx_labels[i].add_theme_color_override("font_color", cur_ic.lerp(_row_target_idx_col[i], w))
				still_dirty = true
			else:
				_row_idx_labels[i].add_theme_color_override("font_color", _row_target_idx_col[i])
			var cur_ac: Color = _row_arrow_labels[i].get_theme_color("font_color")
			if not _color_close(cur_ac, _row_target_arrow_col[i]):
				_row_arrow_labels[i].add_theme_color_override("font_color", cur_ac.lerp(_row_target_arrow_col[i], w))
				still_dirty = true
			else:
				_row_arrow_labels[i].add_theme_color_override("font_color", _row_target_arrow_col[i])
		_row_styles_animating = still_dirty
		_mark_viewport_dirty(2)
	if _vp_dirty_frames > 0:
		_vp_dirty_frames -= 1
		if _vp_dirty_frames == 0 and not _row_styles_animating:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_rows_from_chapter(chapter: ChapterData) -> void:
	var parsed: Array[Dictionary] = []
	if chapter != null and not chapter.summary.strip_edges().is_empty():
		var lines: PackedStringArray = chapter.summary.split("\n", false)
		for line: String in lines:
			var parts: PackedStringArray = line.split("|", false)
			if parts.size() >= 3:
				parsed.append({
					"layer": parts[0].strip_edges(),
					"thickness": parts[1].strip_edges(),
					"diseases": parts[2].strip_edges(),
				})
	if parsed.size() == 7:
		_rows = parsed
	else:
		_rows.clear()
		for item: Dictionary in PDF_SUMMARY_ROWS:
			_rows.append(item.duplicate())
	if _is_ready:
		_populate_rows()
		_refresh_row_styles()
		_mark_viewport_dirty(4)


func show_table() -> void:
	visible = true
	if _is_ready:
		display_root.visible = true
		_refresh_row_styles()
		_mark_viewport_dirty(4)


func hide_table() -> void:
	_hovered_row = -1
	visible = false
	if _is_ready:
		display_root.visible = false
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func set_active_layer(index: int) -> void:
	if index < 0:
		_active_layer = -1
		_all_lit_mode = true
	else:
		_active_layer = clampi(index, 0, maxi(_rows.size() - 1, 0))
		_all_lit_mode = false
	if _is_ready:
		_refresh_row_styles()
		_mark_viewport_dirty(3)


func clear_highlight() -> void:
	_active_layer = -1
	_all_lit_mode = false
	if _is_ready:
		_refresh_row_styles()
		_mark_viewport_dirty(3)


func set_hovered_row(index: int) -> void:
	var clamped: int = index if (index >= 0 and index < _rows.size()) else -1
	if clamped == _hovered_row:
		return
	_hovered_row = clamped
	if _is_ready:
		_refresh_row_styles()
		_mark_viewport_dirty(3)
	if _hovered_row >= 0:
		haptic_requested.emit(0.12, 0.020)
	row_hover_changed.emit(_hovered_row)


func handle_ray_collider(col: Object, clicked: bool) -> bool:
	if not visible or not (col is Area3D):
		return false
	var area := col as Area3D
	if str(area.get_meta("ui_role", "")) != "summary_row":
		return false
	if not is_ancestor_of(area):
		return false
	var idx: int = int(area.get_meta("layer_index", -1))
	if idx < 0 or idx >= _rows.size():
		return false
	set_hovered_row(idx)
	if clicked:
		haptic_requested.emit(0.28, 0.045)
		layer_selected.emit(idx)
	return true


func get_row_count() -> int:
	return _rows.size()


func get_row_data(index: int) -> Dictionary:
	if index < 0 or index >= _rows.size():
		return {}
	return _rows[index].duplicate()


func get_active_layer() -> int:
	return _active_layer


func get_row_hit_areas() -> Array[Area3D]:
	return _row_hit_areas.duplicate()


func _mark_viewport_dirty(frames: int = 3) -> void:
	if not visible:
		return
	_vp_dirty_frames = maxi(_vp_dirty_frames, frames)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _init_3d_frame() -> void:
	viewport.size = VP_SIZE

	var quad := QuadMesh.new()
	quad.size = WORLD_SIZE
	var quad_mat := StandardMaterial3D.new()
	quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	quad_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	quad_mat.cull_mode = BaseMaterial3D.CULL_BACK
	quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	quad_mat.render_priority = render_priority_override
	quad_mat.albedo_texture = viewport.get_texture()
	display_quad.mesh = quad
	display_quad.material_override = quad_mat
	display_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var back_box := BoxMesh.new()
	back_box.size = Vector3(WORLD_SIZE.x + 0.04, WORLD_SIZE.y + 0.04, 0.026)
	var back_mat := StandardMaterial3D.new()
	back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back_mat.albedo_color = Color(0.014, 0.036, 0.088, 1.0)
	frame_backing.mesh = back_box
	frame_backing.material_override = back_mat
	frame_backing.position = Vector3(0.0, 0.0, -0.016)
	frame_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(WORLD_SIZE.x + 0.056, 0.016, 0.034)
	var rail_mat := StandardMaterial3D.new()
	rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rail_mat.albedo_color = COLOR_GOLD
	top_rail.mesh = rail_box
	top_rail.material_override = rail_mat
	top_rail.position = Vector3(0.0, WORLD_SIZE.y * 0.5 + 0.008, -0.004)
	top_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottom_rail.mesh = rail_box
	bottom_rail.material_override = rail_mat
	bottom_rail.position = Vector3(0.0, -WORLD_SIZE.y * 0.5 - 0.008, -0.004)
	bottom_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _build_ui() -> void:
	var root_ctrl := Control.new()
	root_ctrl.name = "UIRoot"
	root_ctrl.position = Vector2.ZERO
	root_ctrl.size = Vector2(VP_SIZE)
	viewport.add_child(root_ctrl)

	var bg_panel := Panel.new()
	bg_panel.position = Vector2.ZERO
	bg_panel.size = Vector2(VP_SIZE)
	var bg_style := StyleBoxFlat.new()
	bg_style.bg_color = COLOR_NAVY_BG
	bg_style.border_width_left = 4
	bg_style.border_width_top = 6
	bg_style.border_width_right = 4
	bg_style.border_width_bottom = 6
	bg_style.border_color = COLOR_GOLD
	bg_panel.add_theme_stylebox_override("panel", bg_style)
	root_ctrl.add_child(bg_panel)

	# Title bar
	var pip := ColorRect.new()
	pip.color = COLOR_CYAN
	pip.position = Vector2(PAD_X, HEADER_Y + 11.0)
	pip.size = Vector2(8.0, 36.0)
	root_ctrl.add_child(pip)

	_title_lbl = _make_ui_label("TWACHA SHARIR – SEVEN LAYERS SUMMARY", Vector2(PAD_X + 22.0, HEADER_Y), Vector2(1020.0, HEADER_H), _ui_font_bold, 34, COLOR_CYAN, HORIZONTAL_ALIGNMENT_LEFT)
	root_ctrl.add_child(_title_lbl)

	var badge := Panel.new()
	badge.position = Vector2(PAD_X + INNER_W - 266.0, HEADER_Y + 9.0)
	badge.size = Vector2(266.0, 40.0)
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.14, 0.11, 0.04, 1.0)
	b_style.border_width_left = 2
	b_style.border_width_top = 2
	b_style.border_width_right = 2
	b_style.border_width_bottom = 2
	b_style.border_color = COLOR_GOLD
	b_style.corner_radius_top_left = 6
	b_style.corner_radius_top_right = 6
	b_style.corner_radius_bottom_left = 6
	b_style.corner_radius_bottom_right = 6
	badge.add_theme_stylebox_override("panel", b_style)
	root_ctrl.add_child(badge)

	_badge_lbl = _make_ui_label("ACHARYA SUSHRUTA", Vector2.ZERO, badge.size, _ui_font_bold, 20, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	badge.add_child(_badge_lbl)

	var div := ColorRect.new()
	div.color = COLOR_GOLD_DIM
	div.position = Vector2(PAD_X, DIVIDER_Y)
	div.size = Vector2(INNER_W, 3.0)
	root_ctrl.add_child(div)

	# Column header strip
	var hdr_bg := Panel.new()
	hdr_bg.position = Vector2(PAD_X, COL_HDR_Y)
	hdr_bg.size = Vector2(INNER_W, COL_HDR_H)
	var h_style := StyleBoxFlat.new()
	h_style.bg_color = Color(0.055, 0.125, 0.240, 1.0)
	h_style.border_width_bottom = 2
	h_style.border_color = COLOR_CYAN
	h_style.corner_radius_top_left = 6
	h_style.corner_radius_top_right = 6
	hdr_bg.add_theme_stylebox_override("panel", h_style)
	root_ctrl.add_child(hdr_bg)

	hdr_bg.add_child(_make_ui_label("LAYER", Vector2(56.0, 0.0), Vector2(COL_LAYER_W - 60.0, COL_HDR_H), _ui_font_bold, 21, COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	hdr_bg.add_child(_make_ui_label("THICKNESS", Vector2(COL_THICK_X, 0.0), Vector2(COL_THICK_W, COL_HDR_H), _ui_font_bold, 21, COLOR_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	hdr_bg.add_child(_make_ui_label("ASSOCIATED DISEASES", Vector2(COL_DIS_X + 18.0, 0.0), Vector2(COL_DIS_W - 24.0, COL_HDR_H), _ui_font_bold, 21, COLOR_GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	hdr_bg.add_child(_make_ui_label("GO", Vector2(COL_ACT_X, 0.0), Vector2(COL_ACT_W, COL_HDR_H), _ui_font_bold, 19, COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER))

	# 7 fixed-height data rows
	_row_panels.clear()
	_row_styles.clear()
	_row_target_bg.clear()
	_row_target_border.clear()
	_row_target_border_left.clear()
	_row_border_left_cur.clear()
	_row_target_pill_bg.clear()
	_row_target_pill_border.clear()
	_row_target_thick_col.clear()
	_row_target_idx_col.clear()
	_row_target_arrow_col.clear()
	_row_idx_labels.clear()
	_row_name_labels.clear()
	_row_thick_pills.clear()
	_row_thick_styles.clear()
	_row_thick_labels.clear()
	_row_dis_labels.clear()
	_row_arrow_labels.clear()
	_row_swatches.clear()

	for i: int in 7:
		var ry: float = TABLE_TOP_Y + float(i) * (ROW_H + ROW_GAP)
		var rp := Panel.new()
		rp.name = "Row_%02d" % (i + 1)
		rp.position = Vector2(PAD_X, ry)
		rp.size = Vector2(INNER_W, ROW_H)

		var rs := StyleBoxFlat.new()
		rs.bg_color = COLOR_ROW_EVEN if (i % 2 == 0) else COLOR_ROW_ODD
		rs.border_width_left = 4
		rs.border_width_top = 1
		rs.border_width_right = 1
		rs.border_width_bottom = 1
		rs.border_color = COLOR_BORDER_IDLE
		rs.corner_radius_top_left = 6
		rs.corner_radius_top_right = 6
		rs.corner_radius_bottom_left = 6
		rs.corner_radius_bottom_right = 6
		rp.add_theme_stylebox_override("panel", rs)
		root_ctrl.add_child(rp)

		var swatch := ColorRect.new()
		swatch.position = Vector2(18.0, 23.0)
		swatch.size = Vector2(10.0, 32.0)
		swatch.color = LAYER_SWATCH_COLORS[i]
		rp.add_child(swatch)

		var idx_lbl := _make_ui_label("%d." % (i + 1), Vector2(38.0, 0.0), Vector2(34.0, ROW_H), _ui_font_bold, 25, COLOR_TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT)
		rp.add_child(idx_lbl)

		var name_lbl := _make_ui_label("", Vector2(74.0, 0.0), Vector2(COL_LAYER_W - 82.0, ROW_H), _ui_font_bold, 28, COLOR_TEXT_LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
		rp.add_child(name_lbl)

		var pill := Panel.new()
		pill.position = Vector2(COL_THICK_X + 18.0, 15.0)
		pill.size = Vector2(COL_THICK_W - 36.0, ROW_H - 30.0)
		var ps := StyleBoxFlat.new()
		ps.bg_color = Color(0.08, 0.16, 0.28, 1.0)
		ps.border_width_left = 2
		ps.border_width_top = 2
		ps.border_width_right = 2
		ps.border_width_bottom = 2
		ps.border_color = Color(0.32, 0.72, 0.90, 0.58)
		ps.corner_radius_top_left = 8
		ps.corner_radius_top_right = 8
		ps.corner_radius_bottom_left = 8
		ps.corner_radius_bottom_right = 8
		pill.add_theme_stylebox_override("panel", ps)
		rp.add_child(pill)

		var thick_lbl := _make_ui_label("", Vector2.ZERO, pill.size, _ui_font_bold, 25, COLOR_CYAN, HORIZONTAL_ALIGNMENT_CENTER)
		pill.add_child(thick_lbl)

		var dis_lbl := _make_ui_label("", Vector2(COL_DIS_X + 18.0, 0.0), Vector2(COL_DIS_W - 24.0, ROW_H), _ui_font_reg, 25, COLOR_TEXT_LIGHT, HORIZONTAL_ALIGNMENT_LEFT)
		dis_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rp.add_child(dis_lbl)

		var arrow_lbl := _make_ui_label("›", Vector2(COL_ACT_X, 0.0), Vector2(COL_ACT_W, ROW_H), _ui_font_bold, 42, COLOR_TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
		rp.add_child(arrow_lbl)

		_row_panels.append(rp)
		_row_styles.append(rs)
		_row_target_bg.append(rs.bg_color)
		_row_target_border.append(rs.border_color)
		_row_target_border_left.append(4.0)
		_row_border_left_cur.append(4.0)
		_row_target_pill_bg.append(ps.bg_color)
		_row_target_pill_border.append(ps.border_color)
		_row_target_thick_col.append(COLOR_CYAN)
		_row_target_idx_col.append(COLOR_TEXT_MUTED)
		_row_target_arrow_col.append(COLOR_TEXT_MUTED)
		_row_swatches.append(swatch)
		_row_idx_labels.append(idx_lbl)
		_row_name_labels.append(name_lbl)
		_row_thick_pills.append(pill)
		_row_thick_styles.append(ps)
		_row_thick_labels.append(thick_lbl)
		_row_dis_labels.append(dis_lbl)
		_row_arrow_labels.append(arrow_lbl)

	# Footer bar
	var footer_text := "Click any row or 3D layer to jump to that chapter  •  Sequential highlight loops 1–7"
	var footer_lbl := _make_ui_label(footer_text, Vector2(PAD_X, FOOTER_Y), Vector2(INNER_W, 34.0), _ui_font_bold, 20, COLOR_TEXT_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	root_ctrl.add_child(footer_lbl)


func _make_ui_label(
	text_val: String,
	pos: Vector2,
	sz: Vector2,
	font_res: Font,
	font_size: int,
	color: Color,
	h_align: HorizontalAlignment
) -> Label:
	var lbl := Label.new()
	lbl.text = text_val
	lbl.position = pos
	lbl.size = sz
	lbl.horizontal_alignment = h_align
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if font_res != null:
		lbl.add_theme_font_override("font", font_res)
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


func _build_hit_areas() -> void:
	for c: Node in hit_areas_root.get_children():
		c.queue_free()
	_row_hit_areas.clear()

	var local_w: float = (INNER_W / float(VP_SIZE.x)) * WORLD_SIZE.x
	var local_h: float = (ROW_H / float(VP_SIZE.y)) * WORLD_SIZE.y

	for i: int in 7:
		var center_y_px: float = TABLE_TOP_Y + float(i) * (ROW_H + ROW_GAP) + ROW_H * 0.5
		var local_y: float = (0.5 - center_y_px / float(VP_SIZE.y)) * WORLD_SIZE.y

		var area := Area3D.new()
		area.name = "RowHit_%02d" % (i + 1)
		area.position = Vector3(0.0, local_y, 0.012)
		area.collision_layer = UI_LAYER_BIT
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.input_ray_pickable = true
		area.set_meta("ui_role", "summary_row")
		area.set_meta("layer_index", i)

		var col := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(local_w, local_h, 0.025)
		col.shape = box
		area.add_child(col)

		area.mouse_entered.connect(func() -> void: set_hovered_row(i))
		area.mouse_exited.connect(func() -> void:
			if _hovered_row == i:
				set_hovered_row(-1)
		)
		area.input_event.connect(_on_row_input_event.bind(i))

		hit_areas_root.add_child(area)
		_row_hit_areas.append(area)


func _populate_rows() -> void:
	var count: int = mini(_rows.size(), _row_name_labels.size())
	for i: int in count:
		var item: Dictionary = _rows[i]
		_row_name_labels[i].text = str(item.get("layer", ""))
		_row_thick_labels[i].text = str(item.get("thickness", ""))
		_row_dis_labels[i].text = str(item.get("diseases", ""))


func _refresh_row_styles(instant: bool = false) -> void:
	for i: int in _row_styles.size():
		var is_active: bool = (i == _active_layer)
		var is_hover: bool = (i == _hovered_row)
		var rs: StyleBoxFlat = _row_styles[i]
		var ps: StyleBoxFlat = _row_thick_styles[i]

		var t_bg: Color
		var t_bd: Color
		var t_bw_l: float
		var t_bw_o: int
		var t_p_bg: Color
		var t_p_bd: Color
		var t_thick: Color
		var t_idx: Color
		var t_arrow: Color

		if is_active:
			t_bg = COLOR_ROW_ACTIVE
			t_bd = COLOR_GOLD
			t_bw_l = 10.0
			t_bw_o = 3
			t_p_bg = Color(0.28, 0.20, 0.04, 1.0)
			t_p_bd = COLOR_GOLD
			t_thick = COLOR_GOLD
			t_idx = COLOR_GOLD
			t_arrow = COLOR_GOLD
			_row_name_labels[i].add_theme_color_override("font_color", Color.WHITE)
			_row_dis_labels[i].add_theme_color_override("font_color", Color.WHITE)
		elif is_hover:
			t_bg = COLOR_ROW_HOVER
			t_bd = COLOR_CYAN
			t_bw_l = 8.0
			t_bw_o = 2
			t_p_bg = Color(0.08, 0.22, 0.36, 1.0)
			t_p_bd = COLOR_CYAN
			t_thick = COLOR_CYAN
			t_idx = COLOR_CYAN
			t_arrow = COLOR_CYAN
			_row_name_labels[i].add_theme_color_override("font_color", Color.WHITE)
			_row_dis_labels[i].add_theme_color_override("font_color", Color.WHITE)
		elif _all_lit_mode:
			t_bg = COLOR_ROW_ALL_LIT
			t_bd = Color(0.32, 0.88, 1.0, 0.72)
			t_bw_l = 6.0
			t_bw_o = 2
			t_p_bg = Color(0.08, 0.18, 0.32, 1.0)
			t_p_bd = Color(0.95, 0.78, 0.34, 0.75)
			t_thick = COLOR_GOLD
			t_idx = COLOR_CYAN
			t_arrow = COLOR_CYAN
			_row_name_labels[i].add_theme_color_override("font_color", COLOR_TEXT_LIGHT)
			_row_dis_labels[i].add_theme_color_override("font_color", COLOR_TEXT_LIGHT)
		else:
			t_bg = COLOR_ROW_EVEN if (i % 2 == 0) else COLOR_ROW_ODD
			t_bd = COLOR_BORDER_IDLE
			t_bw_l = 4.0
			t_bw_o = 1
			t_p_bg = Color(0.08, 0.16, 0.28, 1.0)
			t_p_bd = Color(0.32, 0.72, 0.90, 0.52)
			t_thick = COLOR_CYAN
			t_idx = COLOR_TEXT_MUTED
			t_arrow = COLOR_TEXT_MUTED
			_row_name_labels[i].add_theme_color_override("font_color", COLOR_TEXT_LIGHT)
			_row_dis_labels[i].add_theme_color_override("font_color", COLOR_TEXT_LIGHT)

		_row_target_bg[i] = t_bg
		_row_target_border[i] = t_bd
		_row_target_border_left[i] = t_bw_l
		_row_target_pill_bg[i] = t_p_bg
		_row_target_pill_border[i] = t_p_bd
		_row_target_thick_col[i] = t_thick
		_row_target_idx_col[i] = t_idx
		_row_target_arrow_col[i] = t_arrow
		rs.border_width_top = t_bw_o
		rs.border_width_right = t_bw_o
		rs.border_width_bottom = t_bw_o

		if instant:
			rs.bg_color = t_bg
			rs.border_color = t_bd
			_row_border_left_cur[i] = t_bw_l
			rs.border_width_left = int(round(t_bw_l))
			ps.bg_color = t_p_bg
			ps.border_color = t_p_bd
			_row_thick_labels[i].add_theme_color_override("font_color", t_thick)
			_row_idx_labels[i].add_theme_color_override("font_color", t_idx)
			_row_arrow_labels[i].add_theme_color_override("font_color", t_arrow)

		_row_swatches[i].color = LAYER_SWATCH_COLORS[i]

	_row_styles_animating = not instant


func _on_row_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int, layer_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			haptic_requested.emit(0.28, 0.045)
			layer_selected.emit(layer_idx)
