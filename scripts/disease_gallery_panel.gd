class_name DiseaseGalleryPanel
extends Node3D

signal photo_zoomed(label: String)
signal photo_zoom_closed()
signal card_hover_changed(index: int)
signal haptic_requested(amplitude: float, duration_sec: float)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")

const COLOR_NAVY_BG: Color = Color(0.022, 0.056, 0.125, 1.0)
const COLOR_CARD_BG: Color = Color(0.036, 0.088, 0.180, 1.0)
const COLOR_CARD_HOVER_BG: Color = Color(0.068, 0.170, 0.320, 1.0)
const COLOR_PHOTO_MAT_BG: Color = Color(0.012, 0.024, 0.046, 1.0)
const COLOR_BORDER_IDLE: Color = Color(0.24, 0.56, 0.78, 0.85)
const COLOR_BORDER_HOVER: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_BORDER_ZOOM: Color = Color(0.95, 0.78, 0.34, 1.0)
const COLOR_GOLD: Color = Color(0.92, 0.75, 0.36, 1.0)
const COLOR_GOLD_DIM: Color = Color(0.70, 0.56, 0.28, 1.0)
const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_TEXT_LIGHT: Color = Color(0.95, 0.97, 1.0, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.68, 0.84, 0.98, 1.0)
const COLOR_SCRIM: Color = Color(0.010, 0.022, 0.048, 0.86)

const HEADER_HEIGHT: float = 0.115
const PAD_X: float = 0.055
const PAD_TOP: float = 0.040
const PAD_BOTTOM: float = 0.056
const GAP_X: float = 0.044
const GAP_Y: float = 0.044
const CARD_PAD_X: float = 0.020
const CARD_PAD_TOP: float = 0.018
const CARD_CAPTION_H: float = 0.086
const MAX_ZOOM_IMG_SIZE: Vector2 = Vector2(1.24, 0.76)

const CARD_HOVER_LERP_SPEED: float = 15.0
const ZOOM_OPEN_LERP_SPEED: float = 15.0
const ZOOM_CLOSE_LERP_SPEED: float = 18.0
const SETTLE_EPS: float = 0.002

@export var hide_when_empty: bool = true
@export var default_title: String = "CLINICAL GALLERY"

@onready var panel_root: Node3D = $PanelRoot
@onready var backing_mesh: MeshInstance3D = $PanelRoot/FrameBacking
@onready var top_rail: MeshInstance3D = $PanelRoot/TopRail
@onready var bottom_rail: MeshInstance3D = $PanelRoot/BottomRail
@onready var header_pip: MeshInstance3D = $PanelRoot/HeaderPip
@onready var header_divider: MeshInstance3D = $PanelRoot/HeaderDivider
@onready var title_label: Label3D = $PanelRoot/TitleLabel
@onready var count_label: Label3D = $PanelRoot/CountLabel
@onready var cards_root: Node3D = $PanelRoot/CardsRoot
@onready var zoom_overlay: Node3D = $ZoomOverlay

var _is_ready: bool = false
var _ui_font_reg: FontVariation = null
var _ui_font_bold: FontVariation = null

var _mat_backing: StandardMaterial3D = null
var _mat_gold: StandardMaterial3D = null
var _mat_gold_dim: StandardMaterial3D = null
var _mat_cyan: StandardMaterial3D = null
var _mat_card_idle: StandardMaterial3D = null
var _mat_card_hover: StandardMaterial3D = null
var _mat_photo_mat: StandardMaterial3D = null
var _mat_border_idle: StandardMaterial3D = null
var _mat_border_hover: StandardMaterial3D = null
var _mat_border_zoom: StandardMaterial3D = null
var _mat_scrim: StandardMaterial3D = null

var _labels: PackedStringArray = PackedStringArray()
var _texture_paths: PackedStringArray = PackedStringArray()
var _section_title: String = "CLINICAL GALLERY"
var _panel_size: Vector2 = Vector2(1.6, 0.9)

var _card_records: Array[Dictionary] = []
var _tex_cache: Dictionary = {}
var _hovered_index: int = -1
var _zoomed_index: int = -1
var _zoom_scale_cur: float = 1.0
var _zoom_scale_target: float = 1.0
var _zoom_hiding: bool = false
var _zoom_hide_emit_closed: bool = false
var _zoom_target_world: Vector3 = Vector3.ZERO
var _has_zoom_target: bool = false

# Zoom overlay dynamic nodes
var _zoom_scrim_mesh: MeshInstance3D = null
var _zoom_scrim_area: Area3D = null
var _zoom_card_pivot: Node3D = null
var _zoom_border_mesh: MeshInstance3D = null
var _zoom_bg_mesh: MeshInstance3D = null
var _zoom_photo_mat_mesh: MeshInstance3D = null
var _zoom_photo_mesh: MeshInstance3D = null
var _zoom_top_rail: MeshInstance3D = null
var _zoom_bottom_rail: MeshInstance3D = null
var _zoom_index_label: Label3D = null
var _zoom_title_label: Label3D = null
var _zoom_close_label: Label3D = null
var _zoom_caption_label: Label3D = null
var _zoom_hint_label: Label3D = null
var _zoom_close_area: Area3D = null
var _zoom_close_shape: BoxShape3D = null


func _ready() -> void:
	_ui_font_reg = ShlokaScrollPanel.build_latin_ui_font(false)
	_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_init_materials()
	_build_zoom_overlay()
	_is_ready = true

	if not _texture_paths.is_empty():
		_rebuild_gallery()
	elif hide_when_empty:
		visible = false


func _process(delta: float) -> void:
	if not _is_ready:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	var card_w: float = 1.0 - exp(-CARD_HOVER_LERP_SPEED * dt)

	for i: int in _card_records.size():
		var rec: Dictionary = _card_records[i]
		var root_node: Node3D = rec.get("root") as Node3D
		if root_node == null:
			continue
		var target_scale: float = float(rec.get("target_scale", 1.0))
		var target_z: float = float(rec.get("target_z", 0.0))
		if absf(root_node.scale.x - target_scale) > SETTLE_EPS:
			var next_s: float = lerpf(root_node.scale.x, target_scale, card_w)
			if absf(next_s - target_scale) <= SETTLE_EPS:
				next_s = target_scale
			root_node.scale = Vector3.ONE * next_s
		if absf(root_node.position.z - target_z) > 0.0004:
			var next_z: float = lerpf(root_node.position.z, target_z, card_w)
			if absf(next_z - target_z) <= 0.0004:
				next_z = target_z
			root_node.position.z = next_z
		var b_mat: StandardMaterial3D = rec.get("border_mat") as StandardMaterial3D
		var target_b: Color = rec.get("target_border_col", COLOR_BORDER_IDLE) as Color
		if b_mat != null and not b_mat.albedo_color.is_equal_approx(target_b):
			b_mat.albedo_color = b_mat.albedo_color.lerp(target_b, card_w)
		var bg_mat: StandardMaterial3D = rec.get("bg_mat") as StandardMaterial3D
		var target_bg: Color = rec.get("target_bg_col", COLOR_CARD_BG) as Color
		if bg_mat != null and not bg_mat.albedo_color.is_equal_approx(target_bg):
			bg_mat.albedo_color = bg_mat.albedo_color.lerp(target_bg, card_w)

	if zoom_overlay != null and zoom_overlay.visible and _zoom_card_pivot != null:
		var z_speed: float = ZOOM_CLOSE_LERP_SPEED if _zoom_hiding else ZOOM_OPEN_LERP_SPEED
		var z_w: float = 1.0 - exp(-z_speed * dt)
		if absf(_zoom_scale_cur - _zoom_scale_target) > SETTLE_EPS:
			_zoom_scale_cur = lerpf(_zoom_scale_cur, _zoom_scale_target, z_w)
			if absf(_zoom_scale_cur - _zoom_scale_target) <= SETTLE_EPS:
				_zoom_scale_cur = _zoom_scale_target
			_zoom_card_pivot.scale = Vector3.ONE * maxf(_zoom_scale_cur, 0.01)
		if _zoom_hiding and _zoom_scale_cur <= 0.14:
			_zoom_hiding = false
			zoom_overlay.visible = false
			_zoom_card_pivot.scale = Vector3.ONE
			if _zoom_hide_emit_closed:
				_zoom_hide_emit_closed = false
				photo_zoom_closed.emit()


func _init_materials() -> void:
	_mat_backing = _make_unshaded_mat(Color(0.016, 0.042, 0.098, 1.0), 0, false)
	_mat_gold = _make_unshaded_mat(COLOR_GOLD, 2, false)
	_mat_gold_dim = _make_unshaded_mat(COLOR_GOLD_DIM, 2, false)
	_mat_cyan = _make_unshaded_mat(COLOR_CYAN, 2, false)
	_mat_card_idle = _make_unshaded_mat(COLOR_CARD_BG, 2, false)
	_mat_card_hover = _make_unshaded_mat(COLOR_CARD_HOVER_BG, 2, false)
	_mat_photo_mat = _make_unshaded_mat(COLOR_PHOTO_MAT_BG, 2, false)
	_mat_border_idle = _make_unshaded_mat(COLOR_BORDER_IDLE, 1, false)
	_mat_border_hover = _make_unshaded_mat(COLOR_BORDER_HOVER, 1, false)
	_mat_border_zoom = _make_unshaded_mat(COLOR_BORDER_ZOOM, 1, false)

	_mat_scrim = StandardMaterial3D.new()
	_mat_scrim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_scrim.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_scrim.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	_mat_scrim.cull_mode = BaseMaterial3D.CULL_BACK
	_mat_scrim.albedo_color = COLOR_SCRIM
	_mat_scrim.render_priority = 5

	backing_mesh.material_override = _mat_backing
	top_rail.material_override = _mat_gold
	bottom_rail.material_override = _mat_gold
	header_pip.material_override = _mat_cyan
	header_divider.material_override = _mat_gold_dim

	title_label.font = _ui_font_bold
	title_label.modulate = COLOR_CYAN
	title_label.render_priority = 4
	title_label.outline_size = 0
	title_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	count_label.font = _ui_font_bold
	count_label.modulate = COLOR_GOLD
	count_label.render_priority = 4
	count_label.outline_size = 0
	count_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC


func _make_lit_mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	return mat


func _make_unshaded_mat(color: Color, priority: int, alpha: bool) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = color
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.render_priority = priority
	if alpha:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	else:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	return mat


func _make_photo_mat(tex: Texture2D, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_texture = tex
	mat.albedo_color = Color.WHITE
	mat.render_priority = priority
	return mat


func _build_zoom_overlay() -> void:
	zoom_overlay.visible = false
	zoom_overlay.position = Vector3(0.0, 0.0, 0.24)

	_zoom_scrim_mesh = MeshInstance3D.new()
	_zoom_scrim_mesh.name = "ZoomScrim"
	_zoom_scrim_mesh.position = Vector3(0.0, 0.0, -0.05)
	_zoom_scrim_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_scrim_mesh.material_override = _mat_scrim
	zoom_overlay.add_child(_zoom_scrim_mesh)

	_zoom_scrim_area = Area3D.new()
	_zoom_scrim_area.name = "ZoomScrimArea"
	_zoom_scrim_area.position = Vector3(0.0, 0.0, -0.045)
	_zoom_scrim_area.collision_layer = UI_LAYER_BIT
	_zoom_scrim_area.collision_mask = 0
	_zoom_scrim_area.input_ray_pickable = true
	_zoom_scrim_area.set_meta("ui_role", "disease_zoom_scrim")
	var scrim_col := CollisionShape3D.new()
	scrim_col.name = "CollisionShape3D"
	var scrim_shape := BoxShape3D.new()
	scrim_shape.size = Vector3(1.8, 1.1, 0.02)
	scrim_col.shape = scrim_shape
	_zoom_scrim_area.add_child(scrim_col)
	_zoom_scrim_area.input_event.connect(_on_zoom_area_input)
	zoom_overlay.add_child(_zoom_scrim_area)

	_zoom_card_pivot = Node3D.new()
	_zoom_card_pivot.name = "ZoomCardPivot"
	zoom_overlay.add_child(_zoom_card_pivot)

	_zoom_border_mesh = MeshInstance3D.new()
	_zoom_border_mesh.name = "ZoomBorder"
	_zoom_border_mesh.position = Vector3(0.0, 0.0, -0.008)
	_zoom_border_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_border_mesh.material_override = _make_unshaded_mat(COLOR_BORDER_ZOOM, 6, false)
	_zoom_card_pivot.add_child(_zoom_border_mesh)

	_zoom_bg_mesh = MeshInstance3D.new()
	_zoom_bg_mesh.name = "ZoomBg"
	_zoom_bg_mesh.position = Vector3(0.0, 0.0, -0.004)
	_zoom_bg_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_bg_mesh.material_override = _make_unshaded_mat(COLOR_NAVY_BG, 7, false)
	_zoom_card_pivot.add_child(_zoom_bg_mesh)

	_zoom_top_rail = MeshInstance3D.new()
	_zoom_top_rail.name = "ZoomTopRail"
	_zoom_top_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_top_rail.material_override = _make_unshaded_mat(COLOR_GOLD, 8, false)
	_zoom_card_pivot.add_child(_zoom_top_rail)

	_zoom_bottom_rail = MeshInstance3D.new()
	_zoom_bottom_rail.name = "ZoomBottomRail"
	_zoom_bottom_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_bottom_rail.material_override = _make_unshaded_mat(COLOR_GOLD, 8, false)
	_zoom_card_pivot.add_child(_zoom_bottom_rail)

	_zoom_photo_mat_mesh = MeshInstance3D.new()
	_zoom_photo_mat_mesh.name = "ZoomPhotoMat"
	_zoom_photo_mat_mesh.position = Vector3(0.0, 0.0, 0.002)
	_zoom_photo_mat_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_photo_mat_mesh.material_override = _make_unshaded_mat(COLOR_PHOTO_MAT_BG, 8, false)
	_zoom_card_pivot.add_child(_zoom_photo_mat_mesh)

	_zoom_photo_mesh = MeshInstance3D.new()
	_zoom_photo_mesh.name = "ZoomPhoto"
	_zoom_photo_mesh.position = Vector3(0.0, 0.0, 0.006)
	_zoom_photo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_zoom_card_pivot.add_child(_zoom_photo_mesh)

	_zoom_index_label = _make_label3d("ZoomIndex", _ui_font_bold, 52, 0.00048, COLOR_GOLD, 9)
	_zoom_index_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_zoom_card_pivot.add_child(_zoom_index_label)

	_zoom_title_label = _make_label3d("ZoomTitle", _ui_font_bold, 52, 0.00048, COLOR_CYAN, 9)
	_zoom_title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_card_pivot.add_child(_zoom_title_label)

	_zoom_close_label = _make_label3d("ZoomClose", _ui_font_bold, 50, 0.00046, COLOR_TEXT_LIGHT, 9)
	_zoom_close_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_zoom_close_label.text = "× Close"
	_zoom_card_pivot.add_child(_zoom_close_label)

	_zoom_caption_label = _make_label3d("ZoomCaption", _ui_font_bold, 64, 0.00062, COLOR_TEXT_LIGHT, 9)
	_zoom_caption_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_card_pivot.add_child(_zoom_caption_label)

	_zoom_hint_label = _make_label3d("ZoomHint", _ui_font_bold, 52, 0.00048, COLOR_TEXT_MUTED, 9)
	_zoom_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_hint_label.text = "Click or Trigger to close"
	_zoom_card_pivot.add_child(_zoom_hint_label)

	_zoom_close_area = Area3D.new()
	_zoom_close_area.name = "ZoomCloseArea"
	_zoom_close_area.position = Vector3(0.0, 0.0, 0.012)
	_zoom_close_area.collision_layer = UI_LAYER_BIT
	_zoom_close_area.collision_mask = 0
	_zoom_close_area.input_ray_pickable = true
	_zoom_close_area.set_meta("ui_role", "disease_zoom_close")
	var close_col := CollisionShape3D.new()
	close_col.name = "CollisionShape3D"
	_zoom_close_shape = BoxShape3D.new()
	_zoom_close_shape.size = Vector3(1.0, 0.8, 0.03)
	close_col.shape = _zoom_close_shape
	_zoom_close_area.add_child(close_col)
	_zoom_close_area.input_event.connect(_on_zoom_area_input)
	_zoom_card_pivot.add_child(_zoom_close_area)


func _make_label3d(node_name: String, font_res: Font, font_size: int, px_size: float, color: Color, priority: int) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = node_name
	lbl.font = font_res
	lbl.font_size = font_size * 2
	lbl.pixel_size = px_size * 0.56
	lbl.outline_size = 0
	lbl.modulate = color
	lbl.render_priority = priority
	lbl.shaded = false
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return lbl


func set_chapter_data(chapter: ChapterData) -> void:
	if chapter == null or not chapter.has_diseases():
		clear_gallery()
		return
	var clean_title: String = default_title
	if not chapter.title.is_empty():
		var parts: PackedStringArray = chapter.title.split("–")
		if parts.size() >= 2:
			clean_title = parts[1].strip_edges() + " • CLINICAL GALLERY"
		else:
			clean_title = chapter.title.strip_edges() + " • CLINICAL GALLERY"
	set_diseases(chapter.disease_labels, chapter.disease_texture_paths, clean_title)


func set_diseases(labels: PackedStringArray, texture_paths: PackedStringArray, section_title: String = "") -> void:
	var count: int = mini(labels.size(), texture_paths.size())
	if count <= 0:
		clear_gallery()
		return

	_labels = labels.slice(0, count)
	_texture_paths = texture_paths.slice(0, count)
	_section_title = section_title.strip_edges() if not section_title.strip_edges().is_empty() else default_title
	_hovered_index = -1
	close_zoom(true)

	if _is_ready:
		_rebuild_gallery()
		visible = true
		panel_root.visible = true
	else:
		visible = true


func clear_gallery() -> void:
	_labels = PackedStringArray()
	_texture_paths = PackedStringArray()
	_hovered_index = -1
	close_zoom(true)
	_clear_cards()
	if hide_when_empty:
		visible = false


func get_card_count() -> int:
	return _card_records.size()


func get_panel_size() -> Vector2:
	return _panel_size


func is_zoomed() -> bool:
	return _zoomed_index >= 0


func get_zoomed_index() -> int:
	return _zoomed_index


func get_zoomed_label() -> String:
	if _zoomed_index < 0 or _zoomed_index >= _labels.size():
		return ""
	return _labels[_zoomed_index]


func get_card_label(index: int) -> String:
	if index < 0 or index >= _labels.size():
		return ""
	return _labels[index]


func get_card_hit_areas() -> Array[Area3D]:
	var areas: Array[Area3D] = []
	for rec: Dictionary in _card_records:
		var a: Area3D = rec.get("area") as Area3D
		if a != null:
			areas.append(a)
	return areas


func get_card_image_aspect_ratio(index: int) -> float:
	if index < 0 or index >= _card_records.size():
		return 0.0
	return float(_card_records[index].get("quad_aspect", 0.0))


func get_card_texture_aspect_ratio(index: int) -> float:
	if index < 0 or index >= _card_records.size():
		return 0.0
	return float(_card_records[index].get("tex_aspect", 0.0))


func face_zoom_toward(world_pos: Vector3) -> void:
	_zoom_target_world = world_pos
	_has_zoom_target = true
	_apply_zoom_facing()


func set_hovered_card(index: int) -> void:
	var clamped: int = index if (index >= 0 and index < _card_records.size()) else -1
	if clamped == _hovered_index:
		return
	_hovered_index = clamped
	_refresh_card_highlights()
	if _hovered_index >= 0:
		haptic_requested.emit(0.12, 0.020)
	card_hover_changed.emit(_hovered_index)


func trigger_card(index: int) -> bool:
	return toggle_zoom(index)


func toggle_zoom(index: int) -> bool:
	if index < 0 or index >= _card_records.size():
		return false
	if _zoomed_index == index:
		close_zoom(false)
		return false
	return _open_zoom(index, false)


func open_zoom(index: int, instant: bool = false) -> bool:
	if index < 0 or index >= _card_records.size():
		return false
	return _open_zoom(index, instant)


func close_zoom(instant: bool = false) -> void:
	if _zoomed_index < 0 and (zoom_overlay == null or not zoom_overlay.visible):
		return
	var was_open: bool = _zoomed_index >= 0
	_zoomed_index = -1
	_refresh_card_highlights()

	if zoom_overlay == null:
		return
	if instant or not is_inside_tree():
		_zoom_hiding = false
		_zoom_hide_emit_closed = false
		_zoom_scale_cur = 1.0
		_zoom_scale_target = 1.0
		zoom_overlay.visible = false
		_zoom_card_pivot.scale = Vector3.ONE
		if was_open:
			photo_zoom_closed.emit()
		return

	_zoom_hiding = true
	_zoom_hide_emit_closed = was_open
	_zoom_scale_target = 0.10


func handle_ray_collider(col: Object, clicked: bool) -> bool:
	if not visible or not (col is Area3D):
		return false
	var area := col as Area3D
	var role: String = str(area.get_meta("ui_role", ""))
	if role == "disease_card":
		if not is_ancestor_of(area):
			return false
		var idx: int = int(area.get_meta("card_index", -1))
		if idx < 0 or idx >= _card_records.size():
			return false
		set_hovered_card(idx)
		if clicked:
			haptic_requested.emit(0.28, 0.045)
			toggle_zoom(idx)
		return true
	if role == "disease_zoom_close" or role == "disease_zoom_scrim":
		if not is_ancestor_of(area):
			return false
		if clicked:
			haptic_requested.emit(0.22, 0.035)
			close_zoom(false)
		return true
	return false


func _open_zoom(index: int, instant: bool) -> bool:
	_zoomed_index = index
	var rec: Dictionary = _card_records[index]
	var tex: Texture2D = rec.get("texture") as Texture2D
	var label_text: String = _labels[index]
	var tex_ar: float = float(rec.get("tex_aspect", 1.33))

	var fit_size: Vector2 = _fit_aspect(tex_ar, MAX_ZOOM_IMG_SIZE)
	var card_w: float = maxf(fit_size.x + 0.10, 0.86)
	var top_bar_h: float = 0.095
	var bottom_bar_h: float = 0.145
	var card_h: float = fit_size.y + top_bar_h + bottom_bar_h + 0.04
	var img_y: float = (bottom_bar_h - top_bar_h) * 0.5

	var scrim_mesh := QuadMesh.new()
	scrim_mesh.size = Vector2(maxf(_panel_size.x + 0.14, card_w + 0.18), maxf(_panel_size.y + 0.14, card_h + 0.16))
	_zoom_scrim_mesh.mesh = scrim_mesh
	var scrim_col_shape := (_zoom_scrim_area.get_node("CollisionShape3D") as CollisionShape3D).shape as BoxShape3D
	scrim_col_shape.size = Vector3(scrim_mesh.size.x, scrim_mesh.size.y, 0.02)

	var border_q := QuadMesh.new()
	border_q.size = Vector2(card_w + 0.024, card_h + 0.024)
	_zoom_border_mesh.mesh = border_q

	var bg_q := QuadMesh.new()
	bg_q.size = Vector2(card_w, card_h)
	_zoom_bg_mesh.mesh = bg_q

	var rail_q := QuadMesh.new()
	rail_q.size = Vector2(card_w + 0.036, 0.014)
	_zoom_top_rail.mesh = rail_q
	_zoom_top_rail.position = Vector3(0.0, card_h * 0.5 + 0.006, 0.004)
	_zoom_bottom_rail.mesh = rail_q
	_zoom_bottom_rail.position = Vector3(0.0, -card_h * 0.5 - 0.006, 0.004)

	var mat_q := QuadMesh.new()
	mat_q.size = Vector2(fit_size.x + 0.024, fit_size.y + 0.024)
	_zoom_photo_mat_mesh.mesh = mat_q
	_zoom_photo_mat_mesh.position = Vector3(0.0, img_y, 0.002)

	var photo_q := QuadMesh.new()
	photo_q.size = fit_size
	_zoom_photo_mesh.mesh = photo_q
	_zoom_photo_mesh.position = Vector3(0.0, img_y, 0.006)
	_zoom_photo_mesh.material_override = _make_photo_mat(tex, 9)

	_zoom_index_label.text = "%d / %d" % [index + 1, _card_records.size()]
	_zoom_index_label.position = Vector3(-card_w * 0.5 + 0.042, card_h * 0.5 - 0.048, 0.010)
	_zoom_title_label.text = _section_title.split("•")[0].strip_edges()
	_zoom_title_label.position = Vector3(0.0, card_h * 0.5 - 0.048, 0.010)
	_zoom_close_label.position = Vector3(card_w * 0.5 - 0.042, card_h * 0.5 - 0.048, 0.010)

	_zoom_caption_label.text = label_text
	_zoom_caption_label.width = (card_w - 0.08) / _zoom_caption_label.pixel_size
	_zoom_caption_label.position = Vector3(0.0, -card_h * 0.5 + 0.086, 0.010)
	_zoom_hint_label.position = Vector3(0.0, -card_h * 0.5 + 0.036, 0.010)

	_zoom_close_shape.size = Vector3(card_w + 0.03, card_h + 0.03, 0.03)

	_refresh_card_highlights()
	_apply_zoom_facing()
	zoom_overlay.visible = true
	_zoom_hiding = false
	_zoom_hide_emit_closed = false

	if instant or not is_inside_tree():
		_zoom_scale_cur = 1.0
		_zoom_scale_target = 1.0
		_zoom_card_pivot.scale = Vector3.ONE
	else:
		if _zoom_scale_cur > 0.90 or _zoom_scale_cur < 0.08:
			_zoom_scale_cur = 0.14
		_zoom_scale_target = 1.0
		_zoom_card_pivot.scale = Vector3.ONE * _zoom_scale_cur

	photo_zoomed.emit(label_text)
	return true


func _apply_zoom_facing() -> void:
	if not _has_zoom_target or _zoom_card_pivot == null or not is_inside_tree():
		return
	var local_target: Vector3 = to_local(_zoom_target_world) - zoom_overlay.position
	if Vector2(local_target.x, local_target.z).length_squared() < 0.0025:
		return
	var yaw: float = atan2(local_target.x, local_target.z)
	_zoom_card_pivot.rotation = Vector3(0.0, clampf(yaw, -0.55, 0.55), 0.0)


func _rebuild_gallery() -> void:
	_clear_cards()
	var count: int = mini(_labels.size(), _texture_paths.size())
	if count <= 0:
		return

	var layout: Dictionary = _compute_grid_layout(count)
	var cols: int = int(layout["cols"])
	var rows: int = int(layout["rows"])
	var card_w: float = float(layout["card_w"])
	var card_h: float = float(layout["card_h"])

	var grid_w: float = float(cols) * card_w + float(maxi(cols - 1, 0)) * GAP_X
	var grid_h: float = float(rows) * card_h + float(maxi(rows - 1, 0)) * GAP_Y
	var total_w: float = maxf(grid_w + PAD_X * 2.0, 1.05)
	var total_h: float = HEADER_HEIGHT + PAD_TOP + grid_h + PAD_BOTTOM
	_panel_size = Vector2(total_w, total_h)

	# Frame backing & rails
	var back_box := BoxMesh.new()
	back_box.size = Vector3(total_w, total_h, 0.028)
	backing_mesh.mesh = back_box
	backing_mesh.position = Vector3(0.0, 0.0, -0.020)

	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(total_w + 0.04, 0.016, 0.036)
	top_rail.mesh = rail_box
	top_rail.position = Vector3(0.0, total_h * 0.5 + 0.007, -0.004)
	bottom_rail.mesh = rail_box
	bottom_rail.position = Vector3(0.0, -total_h * 0.5 - 0.007, -0.004)

	var header_center_y: float = total_h * 0.5 - HEADER_HEIGHT * 0.52
	var pip_mesh := QuadMesh.new()
	pip_mesh.size = Vector2(0.014, 0.046)
	header_pip.mesh = pip_mesh
	header_pip.position = Vector3(-total_w * 0.5 + PAD_X, header_center_y, 0.005)

	var div_mesh := QuadMesh.new()
	div_mesh.size = Vector2(total_w - PAD_X * 2.0, 0.005)
	header_divider.mesh = div_mesh
	header_divider.position = Vector3(0.0, total_h * 0.5 - HEADER_HEIGHT, 0.005)

	title_label.text = _section_title
	title_label.position = Vector3(-total_w * 0.5 + PAD_X + 0.028, header_center_y, 0.008)
	title_label.width = (total_w - 0.36) / title_label.pixel_size

	count_label.text = "%d %s" % [count, "PHOTO" if count == 1 else "PHOTOS"]
	count_label.position = Vector3(total_w * 0.5 - PAD_X, header_center_y, 0.008)

	# Build each card immediately visible (zero gate / zero blur)
	var inner_w: float = card_w - CARD_PAD_X * 2.0
	var inner_h: float = card_h - CARD_PAD_TOP - CARD_CAPTION_H
	var grid_top_y: float = total_h * 0.5 - HEADER_HEIGHT - PAD_TOP

	for i: int in count:
		var row: int = int(i / cols)
		var col_in_row: int = i % cols
		var items_in_row: int = mini(cols, count - row * cols)
		var row_w: float = float(items_in_row) * card_w + float(maxi(items_in_row - 1, 0)) * GAP_X
		var cx: float = -row_w * 0.5 + card_w * 0.5 + float(col_in_row) * (card_w + GAP_X)
		var cy: float = grid_top_y - card_h * 0.5 - float(row) * (card_h + GAP_Y)

		var rec: Dictionary = _create_card(i, _labels[i], _texture_paths[i], Vector3(cx, cy, 0.0), card_w, card_h, inner_w, inner_h)
		_card_records.append(rec)

	_refresh_card_highlights()


func _compute_grid_layout(count: int) -> Dictionary:
	if count == 1:
		return {"cols": 1, "rows": 1, "card_w": 0.92, "card_h": 0.66}
	if count == 2:
		return {"cols": 2, "rows": 1, "card_w": 0.72, "card_h": 0.52}
	if count == 3:
		return {"cols": 3, "rows": 1, "card_w": 0.56, "card_h": 0.44}
	if count == 4:
		return {"cols": 4, "rows": 1, "card_w": 0.46, "card_h": 0.40}
	if count <= 6:
		return {"cols": 3, "rows": 2, "card_w": 0.52, "card_h": 0.41}
	var cols: int = maxi(3, int(ceil(sqrt(float(count) * 1.4))))
	var rows: int = int(ceil(float(count) / float(cols)))
	return {"cols": cols, "rows": rows, "card_w": 0.44, "card_h": 0.36}


func _create_card(
	index: int,
	label_text: String,
	tex_path: String,
	pos: Vector3,
	card_w: float,
	card_h: float,
	inner_w: float,
	inner_h: float
) -> Dictionary:
	var card := Node3D.new()
	card.name = "Card_%02d" % (index + 1)
	card.position = pos
	cards_root.add_child(card)

	var border_mat: StandardMaterial3D = _make_unshaded_mat(COLOR_BORDER_IDLE, 1, false)
	var border_mesh := MeshInstance3D.new()
	border_mesh.name = "Border"
	var bq := QuadMesh.new()
	bq.size = Vector2(card_w + 0.012, card_h + 0.012)
	border_mesh.mesh = bq
	border_mesh.position = Vector3(0.0, 0.0, 0.002)
	border_mesh.material_override = border_mat
	border_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(border_mesh)

	var bg_mat: StandardMaterial3D = _make_unshaded_mat(COLOR_CARD_BG, 2, false)
	var bg_mesh := MeshInstance3D.new()
	bg_mesh.name = "Bg"
	var bgq := QuadMesh.new()
	bgq.size = Vector2(card_w, card_h)
	bg_mesh.mesh = bgq
	bg_mesh.position = Vector3(0.0, 0.0, 0.006)
	bg_mesh.material_override = bg_mat
	bg_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(bg_mesh)

	var img_center_y: float = card_h * 0.5 - CARD_PAD_TOP - inner_h * 0.5
	var mat_bg := MeshInstance3D.new()
	mat_bg.name = "PhotoMat"
	var mq := QuadMesh.new()
	mq.size = Vector2(inner_w, inner_h)
	mat_bg.mesh = mq
	mat_bg.position = Vector3(0.0, img_center_y, 0.010)
	mat_bg.material_override = _mat_photo_mat
	mat_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(mat_bg)

	var tex: Texture2D = _load_texture_safe(tex_path)
	var tex_ar: float = 1.3333
	if tex != null and tex.get_height() > 0:
		tex_ar = float(tex.get_width()) / float(tex.get_height())
	var fit: Vector2 = _fit_aspect(tex_ar, Vector2(inner_w - 0.008, inner_h - 0.008))

	var photo_mesh := MeshInstance3D.new()
	photo_mesh.name = "Photo"
	var pq := QuadMesh.new()
	pq.size = fit
	photo_mesh.mesh = pq
	photo_mesh.position = Vector3(0.0, img_center_y, 0.014)
	if tex != null:
		photo_mesh.material_override = _make_photo_mat(tex, 3)
	else:
		photo_mesh.material_override = _mat_photo_mat
		push_warning("DiseaseGalleryPanel: missing texture at %s" % tex_path)
	photo_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	card.add_child(photo_mesh)

	var caption := _make_label3d("Caption", _ui_font_bold, 56, 0.00049, COLOR_TEXT_LIGHT, 4)
	caption.text = label_text
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	caption.width = (card_w - 0.028) / caption.pixel_size
	caption.position = Vector3(0.0, -card_h * 0.5 + CARD_CAPTION_H * 0.5, 0.016)
	card.add_child(caption)

	var area := Area3D.new()
	area.name = "HitArea"
	area.position = Vector3(0.0, 0.0, 0.018)
	area.collision_layer = UI_LAYER_BIT
	area.collision_mask = 0
	area.input_ray_pickable = true
	area.set_meta("ui_role", "disease_card")
	area.set_meta("card_index", index)
	area.set_meta("disease_label", label_text)

	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(card_w, card_h, 0.030)
	col.shape = shape
	area.add_child(col)

	area.mouse_entered.connect(_on_card_mouse_entered.bind(index))
	area.mouse_exited.connect(_on_card_mouse_exited.bind(index))
	area.input_event.connect(_on_card_input_event.bind(index))
	card.add_child(area)

	return {
		"root": card,
		"border": border_mesh,
		"border_mat": border_mat,
		"bg": bg_mesh,
		"bg_mat": bg_mat,
		"photo": photo_mesh,
		"caption": caption,
		"area": area,
		"texture": tex,
		"tex_aspect": tex_ar,
		"quad_aspect": fit.x / maxf(fit.y, 0.0001),
		"target_scale": 1.0,
		"target_z": 0.0,
		"target_border_col": COLOR_BORDER_IDLE,
		"target_bg_col": COLOR_CARD_BG,
	}


func _fit_aspect(src_aspect: float, box_size: Vector2) -> Vector2:
	var ar: float = maxf(src_aspect, 0.05)
	var box_ar: float = box_size.x / maxf(box_size.y, 0.001)
	if ar >= box_ar:
		return Vector2(box_size.x, box_size.x / ar)
	return Vector2(box_size.y * ar, box_size.y)


func _load_texture_safe(path: String) -> Texture2D:
	if path.is_empty():
		return null
	if _tex_cache.has(path):
		return _tex_cache[path] as Texture2D

	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		tex = load(path) as Texture2D
	if tex == null:
		var abs_path: String = ProjectSettings.globalize_path(path)
		if FileAccess.file_exists(abs_path):
			var img := Image.load_from_file(abs_path)
			if img != null and not img.is_empty():
				img.generate_mipmaps()
				tex = ImageTexture.create_from_image(img)
	if tex != null:
		_tex_cache[path] = tex
	return tex


func _refresh_card_highlights() -> void:
	for i: int in _card_records.size():
		var rec: Dictionary = _card_records[i]
		var is_zoom: bool = (i == _zoomed_index)
		var is_hover: bool = (i == _hovered_index)

		var target_border: Color = COLOR_BORDER_ZOOM if is_zoom else (COLOR_BORDER_HOVER if is_hover else COLOR_BORDER_IDLE)
		var target_bg: Color = COLOR_CARD_HOVER_BG if (is_hover or is_zoom) else COLOR_CARD_BG
		rec["target_border_col"] = target_border
		rec["target_bg_col"] = target_bg
		rec["target_scale"] = 1.038 if is_hover else (1.015 if is_zoom else 1.0)
		rec["target_z"] = 0.014 if is_hover else 0.0

		if not is_inside_tree():
			var b_mat: StandardMaterial3D = rec.get("border_mat") as StandardMaterial3D
			var bg_mat: StandardMaterial3D = rec.get("bg_mat") as StandardMaterial3D
			var root_node: Node3D = rec.get("root") as Node3D
			if b_mat != null:
				b_mat.albedo_color = target_border
			if bg_mat != null:
				bg_mat.albedo_color = target_bg
			if root_node != null:
				root_node.scale = Vector3.ONE * float(rec["target_scale"])
				root_node.position.z = float(rec["target_z"])


func _clear_cards() -> void:
	for rec: Dictionary in _card_records:
		var root_node: Node3D = rec.get("root") as Node3D
		if root_node != null:
			root_node.queue_free()
	_card_records.clear()


func _on_card_mouse_entered(index: int) -> void:
	if _zoomed_index < 0:
		set_hovered_card(index)


func _on_card_mouse_exited(index: int) -> void:
	if _hovered_index == index:
		set_hovered_card(-1)


func _on_card_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int, index: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			toggle_zoom(index)


func _on_zoom_area_input(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close_zoom(false)
