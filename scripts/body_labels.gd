class_name BodyLabels
extends Node3D

signal chapter_hovered(index: int)
signal chapter_selected(index: int)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")

@export var column_offset_x: float = 1.12
@export var row_top_y: float = 2.04
@export var row_bottom_y: float = 0.74
@export var arc_forward_z: float = 0.36
@export var panel_size: Vector2 = Vector2(0.72, 0.185)
@export var reveal_duration: float = 0.30
@export var reveal_stagger: float = 0.028
@export var hide_duration: float = 0.18
@export var slide_in_offset: float = 0.24

@onready var header_root: Node3D = $Header
@onready var header_title: Label3D = $Header/TitleLabel
@onready var header_subtitle: Label3D = $Header/SubtitleLabel
@onready var labels_root: Node3D = $Labels
@onready var connectors_mesh: MeshInstance3D = $Connectors

var _entries: Array[Dictionary] = []
var _label_roots: Array[Node3D] = []
var _label_bg_meshes: Array[MeshInstance3D] = []
var _label_top_edges: Array[MeshInstance3D] = []
var _label_bottom_edges: Array[MeshInstance3D] = []
var _label_accents: Array[MeshInstance3D] = []
var _label_dots: Array[MeshInstance3D] = []
var _label_titles: Array[Label3D] = []
var _label_numbers: Array[Label3D] = []
var _label_tags: Array[Label3D] = []
var _label_areas: Array[Area3D] = []
var _label_base_positions: Array[Vector3] = []
var _label_sides: Array[float] = []
var _label_row_indices: Array[int] = []
var _label_reveal_t: Array[float] = []
var _label_hover_scale: Array[float] = []

var _mat_normal: StandardMaterial3D = null
var _mat_locked: StandardMaterial3D = null
var _mat_hover: StandardMaterial3D = null
var _mat_selected: StandardMaterial3D = null
var _mat_accent_cyan: StandardMaterial3D = null
var _mat_accent_gold: StandardMaterial3D = null
var _mat_accent_visited: StandardMaterial3D = null
var _mat_accent_dim: StandardMaterial3D = null
var _mat_border_dim: StandardMaterial3D = null
var _mat_connector: StandardMaterial3D = null
var _panel_quad: QuadMesh = null
var _accent_quad: QuadMesh = null
var _edge_quad: QuadMesh = null
var _dot_quad: QuadMesh = null
var _box_shape: BoxShape3D = null
var _line_mesh: ArrayMesh = null

var _hovered_index: int = -1
var _selected_index: int = 0
var _visited_indices: Dictionary = {}
var _hit_enabled: bool = true
var _ui_font_bold: FontVariation = null
var _player_head_pos: Vector3 = Vector3(0.0, 1.65, 3.20)
var _body_head_top_y: float = 2.48
var _body_scale: float = 1.0
var _orbit_yaw: float = 0.0
var _is_revealed: bool = false
var _reveal_elapsed: float = 0.0
var _global_reveal: float = 0.0
var _header_reveal: float = 0.0
var _animating: bool = false


func _ready() -> void:
	_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_init_shared_resources()
	if _ui_font_bold != null:
		header_title.font = _ui_font_bold
		header_subtitle.font = _ui_font_bold
	header_title.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	header_subtitle.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_entries = SceneCatalog.SCENES.duplicate(true)
	_build_labels()
	_update_visual_states()
	_apply_reveal_instant(0.0)
	_update_orbit_and_connectors()


func _init_shared_resources() -> void:
	_panel_quad = QuadMesh.new()
	_panel_quad.size = panel_size

	_accent_quad = QuadMesh.new()
	_accent_quad.size = Vector2(0.018, panel_size.y)

	_edge_quad = QuadMesh.new()
	_edge_quad.size = Vector2(panel_size.x, 0.010)

	_dot_quad = QuadMesh.new()
	_dot_quad.size = Vector2(0.022, 0.022)

	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(panel_size.x, panel_size.y, 0.03)

	_mat_normal = _make_panel_mat(Color(0.025, 0.095, 0.22, 0.94), 1)
	_mat_locked = _make_panel_mat(Color(0.02, 0.06, 0.14, 0.90), 1)
	_mat_hover = _make_panel_mat(Color(0.07, 0.24, 0.50, 0.97), 1)
	_mat_selected = _make_panel_mat(Color(0.07, 0.20, 0.36, 0.97), 1)

	_mat_accent_cyan = _make_unshaded_mat(Color(0.28, 0.88, 1.0, 1.0), 2)
	_mat_accent_gold = _make_unshaded_mat(Color(1.0, 0.80, 0.30, 1.0), 2)
	_mat_accent_visited = _make_unshaded_mat(Color(0.24, 0.96, 0.66, 1.0), 2)
	_mat_accent_dim = _make_unshaded_mat(Color(0.24, 0.56, 0.88, 0.85), 2)
	_mat_border_dim = _make_unshaded_mat(Color(0.18, 0.44, 0.72, 0.65), 2)

	_mat_connector = StandardMaterial3D.new()
	_mat_connector.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_connector.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_connector.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat_connector.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_connector.albedo_color = Color(0.28, 0.80, 1.0, 0.56)
	_mat_connector.render_priority = 0

	_line_mesh = ArrayMesh.new()
	connectors_mesh.mesh = _line_mesh
	connectors_mesh.material_override = _mat_connector


func _make_panel_mat(color: Color, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.render_priority = priority
	return mat


func _make_unshaded_mat(color: Color, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = color
	mat.render_priority = priority
	return mat


func _build_labels() -> void:
	var total: int = _entries.size()
	var left_count: int = ceili(total / 2.0)
	var right_count: int = total - left_count

	for i in total:
		var entry: Dictionary = _entries[i]
		var is_left: bool = i < left_count
		var col_idx: int = i if is_left else (i - left_count)
		var col_count: int = left_count if is_left else right_count
		var row_t: float = 0.0 if col_count <= 1 else float(col_idx) / float(col_count - 1)
		var side: float = -1.0 if is_left else 1.0
		var y: float = lerpf(row_top_y, row_bottom_y, row_t)
		var curve: float = sin(row_t * PI)
		var x: float = side * (column_offset_x + curve * 0.14)
		var z: float = arc_forward_z * (0.45 + 0.55 * curve)
		var base_pos := Vector3(x, y, z)
		_label_base_positions.append(base_pos)
		_label_sides.append(side)
		_label_row_indices.append(col_idx)
		_label_reveal_t.append(0.0)
		_label_hover_scale.append(1.0)

		var root := Node3D.new()
		root.name = "ChapterLabel_%02d" % (i + 1)
		root.position = base_pos
		# Slight inward angle toward viewer so curved columns read cleanly in VR.
		root.rotation = Vector3(0.0, -side * deg_to_rad(10.0), 0.0)
		labels_root.add_child(root)

		var bg := MeshInstance3D.new()
		bg.mesh = _panel_quad
		bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bg)

		var top_edge := MeshInstance3D.new()
		top_edge.mesh = _edge_quad
		top_edge.material_override = _mat_border_dim
		top_edge.position = Vector3(0.0, panel_size.y * 0.5 - 0.005, 0.002)
		root.add_child(top_edge)

		var bottom_edge := MeshInstance3D.new()
		bottom_edge.mesh = _edge_quad
		bottom_edge.material_override = _mat_border_dim
		bottom_edge.position = Vector3(0.0, -panel_size.y * 0.5 + 0.005, 0.002)
		root.add_child(bottom_edge)

		var accent := MeshInstance3D.new()
		accent.mesh = _accent_quad
		accent.position = Vector3(-side * (panel_size.x * 0.5 - 0.009), 0.0, 0.003)
		root.add_child(accent)

		var dot := MeshInstance3D.new()
		dot.mesh = _dot_quad
		dot.material_override = _mat_accent_gold
		dot.position = Vector3(panel_size.x * 0.5 - 0.028, 0.052, 0.005)
		dot.visible = false
		root.add_child(dot)

		var num_label := Label3D.new()
		var num_val: int = int(entry.get("number", i + 1))
		num_label.text = "%02d" % num_val
		if _ui_font_bold != null:
			num_label.font = _ui_font_bold
		num_label.font_size = 112
		num_label.pixel_size = 0.00044
		num_label.outline_size = 0
		num_label.shaded = false
		num_label.render_priority = 3
		num_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		num_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		num_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		num_label.position = Vector3(-panel_size.x * 0.5 + 0.068, 0.0, 0.007)
		root.add_child(num_label)

		var title_label := Label3D.new()
		title_label.text = str(entry.get("title", "Chapter %d" % (i + 1)))
		if _ui_font_bold != null:
			title_label.font = _ui_font_bold
		title_label.font_size = 96
		title_label.pixel_size = 0.00032
		title_label.outline_size = 0
		title_label.shaded = false
		title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		title_label.width = (panel_size.x - 0.165) / title_label.pixel_size
		title_label.render_priority = 3
		title_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		title_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		title_label.position = Vector3(-panel_size.x * 0.5 + 0.120, 0.025, 0.007)
		root.add_child(title_label)

		var available: bool = SceneCatalog.is_available(entry)
		var tag_label := Label3D.new()
		tag_label.text = "Active Scene" if (i == _selected_index and available) else ("Open Scene" if available else "Coming soon")
		if _ui_font_bold != null:
			tag_label.font = _ui_font_bold
		tag_label.font_size = 84
		tag_label.pixel_size = 0.00028
		tag_label.outline_size = 0
		tag_label.shaded = false
		tag_label.render_priority = 3
		tag_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		tag_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		tag_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		tag_label.position = Vector3(-panel_size.x * 0.5 + 0.120, -0.050, 0.007)
		root.add_child(tag_label)

		var area := Area3D.new()
		area.name = "HitArea"
		area.collision_layer = 0
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = false
		area.set_meta("chapter_index", i)
		var col_shape := CollisionShape3D.new()
		col_shape.shape = _box_shape
		area.add_child(col_shape)
		root.add_child(area)

		_label_roots.append(root)
		_label_bg_meshes.append(bg)
		_label_top_edges.append(top_edge)
		_label_bottom_edges.append(bottom_edge)
		_label_accents.append(accent)
		_label_dots.append(dot)
		_label_numbers.append(num_label)
		_label_titles.append(title_label)
		_label_tags.append(tag_label)
		_label_areas.append(area)


func set_tracking_context(head_pos: Vector3, body_head_top_y: float, body_scale: float, body_facing_yaw: float) -> void:
	_player_head_pos = head_pos
	_body_head_top_y = body_head_top_y
	_body_scale = body_scale
	_orbit_yaw = body_facing_yaw


func set_visited_chapter_ids(ids: PackedStringArray) -> void:
	_visited_indices.clear()
	for i in _entries.size():
		var entry_id: String = str(_entries[i].get("id", ""))
		if not entry_id.is_empty() and ids.has(entry_id):
			_visited_indices[i] = true
	_update_visual_states()


func is_index_visited(index: int) -> bool:
	return bool(_visited_indices.get(index, false))


func set_hit_enabled(enabled: bool) -> void:
	_hit_enabled = enabled
	for i in _label_areas.size():
		var active_hit: bool = _hit_enabled and _is_revealed and _label_reveal_t[i] >= 0.45
		_label_areas[i].collision_layer = UI_LAYER_BIT if active_hit else 0
		_label_areas[i].monitorable = active_hit
	if not _hit_enabled:
		set_hovered_index(-1)


func get_hit_areas() -> Array[Area3D]:
	return _label_areas.duplicate()


func set_revealed(revealed: bool) -> void:
	if _is_revealed == revealed and not _animating:
		return
	if _is_revealed == revealed:
		return
	_is_revealed = revealed
	_reveal_elapsed = 0.0
	_animating = true
	if _is_revealed:
		labels_root.visible = true
		header_root.visible = true
		connectors_mesh.visible = true
		_update_orbit_and_connectors()
	else:
		# Immediately disable hit areas while collapsing so invisible labels cannot be clicked.
		for area in _label_areas:
			area.collision_layer = 0
			area.monitorable = false
		set_hovered_index(-1)


func is_revealed() -> bool:
	return _is_revealed


func set_reveal_immediate(revealed: bool) -> void:
	_is_revealed = revealed
	_animating = false
	_apply_reveal_instant(1.0 if revealed else 0.0)
	_update_orbit_and_connectors()


func set_hovered_index(index: int) -> void:
	var clamped: int = index if (_is_revealed and index >= 0 and index < _entries.size()) else -1
	if clamped == _hovered_index:
		return
	_hovered_index = clamped
	_update_visual_states()
	if _hovered_index >= 0:
		chapter_hovered.emit(_hovered_index)


func get_hovered_index() -> int:
	return _hovered_index


func set_selected_index(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	if not SceneCatalog.is_available(_entries[index]):
		return
	_selected_index = index
	_update_visual_states()


func select_chapter(index: int) -> void:
	if index < 0 or index >= _entries.size():
		return
	if not SceneCatalog.is_available(_entries[index]):
		return
	_selected_index = index
	_update_visual_states()
	chapter_selected.emit(index)


func get_selected_index() -> int:
	return _selected_index


func _process(delta: float) -> void:
	_step_reveal_animation(delta)

	for i in _label_roots.size():
		var available: bool = SceneCatalog.is_available(_entries[i])
		var target_hover: float = (1.07 if available else 1.01) if i == _hovered_index else (1.03 if i == _selected_index else 1.0)
		_label_hover_scale[i] = lerpf(_label_hover_scale[i], target_hover, 1.0 - exp(-14.0 * delta))
		_apply_label_transform_and_alpha(i)

	if labels_root.visible or header_root.visible:
		_update_orbit_and_connectors()


func _step_reveal_animation(delta: float) -> void:
	if not _animating:
		return

	_reveal_elapsed += delta
	if _is_revealed:
		var all_done: bool = true
		var sum_t: float = 0.0
		for i in _label_roots.size():
			var start_t: float = float(_label_row_indices[i]) * reveal_stagger
			var local_u: float = clampf((_reveal_elapsed - start_t) / maxf(reveal_duration, 0.001), 0.0, 1.0)
			var eased: float = 1.0 - pow(1.0 - local_u, 4.0)
			_label_reveal_t[i] = eased
			sum_t += eased
			var can_hit: bool = _hit_enabled and local_u >= 0.45
			_label_areas[i].collision_layer = UI_LAYER_BIT if can_hit else 0
			_label_areas[i].monitorable = can_hit
			if local_u < 1.0:
				all_done = false

		_global_reveal = sum_t / maxf(float(_label_roots.size()), 1.0)
		var header_u: float = clampf(_reveal_elapsed / maxf(reveal_duration, 0.001), 0.0, 1.0)
		_header_reveal = 1.0 - pow(1.0 - header_u, 3.0)
		if all_done and header_u >= 1.0:
			_animating = false
	else:
		var u: float = clampf(_reveal_elapsed / maxf(hide_duration, 0.001), 0.0, 1.0)
		var rem: float = 1.0 - (u * u * u)
		for i in _label_roots.size():
			_label_reveal_t[i] = minf(_label_reveal_t[i], rem)
		_global_reveal = minf(_global_reveal, rem)
		_header_reveal = minf(_header_reveal, rem)
		if u >= 1.0:
			_apply_reveal_instant(0.0)
			_animating = false


func _apply_reveal_instant(t: float) -> void:
	_global_reveal = t
	_header_reveal = t
	var show_any: bool = t > 0.001
	labels_root.visible = show_any
	header_root.visible = show_any
	connectors_mesh.visible = show_any
	for i in _label_roots.size():
		_label_reveal_t[i] = t
		var active_hit: bool = _hit_enabled and t >= 0.5
		_label_areas[i].collision_layer = UI_LAYER_BIT if active_hit else 0
		_label_areas[i].monitorable = active_hit
		_apply_label_transform_and_alpha(i)
	_apply_header_alpha()


func _apply_label_transform_and_alpha(i: int) -> void:
	var r: float = _label_reveal_t[i]
	var side: float = _label_sides[i]
	var base: Vector3 = _label_base_positions[i]
	_label_roots[i].position = Vector3(base.x - side * slide_in_offset * (1.0 - r), base.y, base.z)
	var s: float = lerpf(0.76, 1.0, r) * _label_hover_scale[i]
	_label_roots[i].scale = Vector3.ONE * maxf(s, 0.01)

	var transp: float = clampf(1.0 - r, 0.0, 1.0)
	_label_bg_meshes[i].transparency = transp
	_label_top_edges[i].transparency = transp
	_label_bottom_edges[i].transparency = transp
	_label_accents[i].transparency = transp
	_label_dots[i].transparency = transp
	_label_numbers[i].transparency = transp
	_label_titles[i].transparency = transp
	_label_tags[i].transparency = transp


func _apply_header_alpha() -> void:
	var transp: float = clampf(1.0 - _header_reveal, 0.0, 1.0)
	header_title.transparency = transp
	header_subtitle.transparency = transp


func _update_visual_states() -> void:
	for i in _entries.size():
		var entry: Dictionary = _entries[i]
		var available: bool = SceneCatalog.is_available(entry)
		var is_hovered: bool = (i == _hovered_index)
		var is_selected: bool = (i == _selected_index)
		var is_visited: bool = bool(_visited_indices.get(i, false))

		if not available:
			_label_bg_meshes[i].material_override = _mat_locked
			_label_accents[i].material_override = _mat_accent_dim
			_label_numbers[i].modulate = Color(0.50, 0.66, 0.84, 0.78)
			_label_titles[i].modulate = Color(0.76, 0.82, 0.90, 0.80)
			_label_tags[i].text = "Locked • Coming soon" if is_hovered else "Coming soon"
			_label_tags[i].modulate = Color(0.68, 0.76, 0.88, 0.92) if is_hovered else Color(0.54, 0.68, 0.84, 0.76)
			_label_dots[i].visible = false
			continue

		if is_hovered:
			_label_bg_meshes[i].material_override = _mat_hover
		elif is_selected:
			_label_bg_meshes[i].material_override = _mat_selected
		else:
			_label_bg_meshes[i].material_override = _mat_normal

		if is_selected:
			_label_accents[i].material_override = _mat_accent_gold
			_label_numbers[i].modulate = Color(1.0, 0.85, 0.36, 1.0)
			_label_titles[i].modulate = Color(1.0, 0.99, 0.94, 1.0)
			_label_tags[i].text = "Active Scene"
			_label_tags[i].modulate = Color(1.0, 0.82, 0.42, 1.0)
			_label_dots[i].material_override = _mat_accent_gold
			_label_dots[i].visible = true
		elif is_hovered:
			_label_accents[i].material_override = _mat_accent_cyan
			_label_numbers[i].modulate = Color(0.45, 0.94, 1.0, 1.0)
			_label_titles[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
			_label_tags[i].text = "Click / Trigger to open"
			_label_tags[i].modulate = Color(0.55, 0.92, 1.0, 1.0)
			_label_dots[i].material_override = _mat_accent_visited
			_label_dots[i].visible = is_visited
		else:
			_label_accents[i].material_override = _mat_accent_visited if is_visited else _mat_accent_cyan
			_label_numbers[i].modulate = Color(0.32, 0.96, 0.72, 1.0) if is_visited else Color(0.32, 0.88, 1.0, 1.0)
			_label_titles[i].modulate = Color(0.95, 0.98, 1.0, 1.0)
			_label_tags[i].text = "Visited • Open Scene" if is_visited else "Open Scene"
			_label_tags[i].modulate = Color(0.38, 0.94, 0.72, 0.96) if is_visited else Color(0.50, 0.84, 1.0, 0.95)
			_label_dots[i].material_override = _mat_accent_visited
			_label_dots[i].visible = is_visited


func _update_orbit_and_connectors() -> void:
	# Rotate the entire left/right column arc with the body so labels follow the player seamlessly.
	labels_root.rotation = Vector3(0.0, _orbit_yaw, 0.0)
	header_root.position = Vector3(0.0, _body_head_top_y + 0.22 + (1.0 - _header_reveal) * 0.14, 0.0)
	header_root.rotation = Vector3(0.0, _orbit_yaw, 0.0)
	_apply_header_alpha()

	connectors_mesh.transparency = clampf(1.0 - _global_reveal, 0.0, 1.0)
	if not connectors_mesh.visible or _global_reveal <= 0.01:
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var body_anchor_x: float = 0.40 * _body_scale
	var half_h: float = 0.0024

	for i in _label_roots.size():
		var root: Node3D = _label_roots[i]
		var side: float = _label_sides[i]
		var inner_local := Vector3(-side * (panel_size.x * 0.5), 0.0, 0.0)
		var start_world: Vector3 = root.to_global(inner_local)
		var start_local: Vector3 = connectors_mesh.to_local(start_world)
		var anchor_rotated := Vector3(side * body_anchor_x, 0.0, 0.0).rotated(Vector3.UP, _orbit_yaw)
		var end_local := Vector3(anchor_rotated.x, start_local.y, anchor_rotated.z)
		var up := Vector3(0.0, half_h, 0.0)
		st.add_vertex(start_local - up)
		st.add_vertex(start_local + up)
		st.add_vertex(end_local + up)
		st.add_vertex(start_local - up)
		st.add_vertex(end_local + up)
		st.add_vertex(end_local - up)

	_line_mesh.clear_surfaces()
	st.commit(_line_mesh)
