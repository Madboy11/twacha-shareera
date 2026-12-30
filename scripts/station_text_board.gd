class_name StationTextBoard
extends Node3D

const COLOR_NAVY_BG: Color = Color(0.018, 0.048, 0.112, 1.0)
const COLOR_CARD_BG: Color = Color(0.032, 0.082, 0.172, 1.0)
const COLOR_GOLD: Color = Color(0.94, 0.76, 0.34, 1.0)
const COLOR_GOLD_DIM: Color = Color(0.70, 0.56, 0.28, 1.0)
const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_TEXT_LIGHT: Color = Color(0.95, 0.97, 1.0, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.74, 0.88, 1.0, 1.0)

var _ui_font_bold: FontVariation = null
var _ui_font_reg: FontVariation = null
var _content_root: Node3D = null

var _mat_bg: StandardMaterial3D = null
var _mat_card: StandardMaterial3D = null
var _mat_gold: StandardMaterial3D = null
var _mat_gold_dim: StandardMaterial3D = null
var _mat_cyan: StandardMaterial3D = null


func _ready() -> void:
	_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_ui_font_reg = ShlokaScrollPanel.build_latin_ui_font(false)
	_init_mats()
	_content_root = Node3D.new()
	_content_root.name = "BoardContent"
	add_child(_content_root)


func _ensure_ready() -> void:
	if _content_root == null:
		_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
		_ui_font_reg = ShlokaScrollPanel.build_latin_ui_font(false)
		_init_mats()
		_content_root = Node3D.new()
		_content_root.name = "BoardContent"
		add_child(_content_root)


func _init_mats() -> void:
	_mat_bg = _make_unshaded(COLOR_NAVY_BG, 0)
	_mat_card = _make_unshaded(COLOR_CARD_BG, 1)
	_mat_gold = _make_unshaded(COLOR_GOLD, 2)
	_mat_gold_dim = _make_unshaded(COLOR_GOLD_DIM, 2)
	_mat_cyan = _make_unshaded(COLOR_CYAN, 2)


func _make_unshaded(col: Color, prio: int) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.albedo_color = col
	m.render_priority = prio
	return m


func clear_board() -> void:
	_ensure_ready()
	for child: Node in _content_root.get_children():
		child.queue_free()
	visible = false


func show_layer_strip(header_text: String, items: PackedStringArray, width: float = 1.98, height: float = 0.215) -> void:
	_ensure_ready()
	clear_board()
	visible = true

	_build_frame(width, height)

	var hdr := _make_label("StripHeader", header_text, _ui_font_bold, 44, 0.00058, COLOR_CYAN, 4)
	hdr.position = Vector3(-width * 0.5 + 0.052, height * 0.23, 0.010)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_content_root.add_child(hdr)

	var joined: String = "   •   ".join(items)
	var list_lbl := _make_label("StripItems", joined, _ui_font_bold, 50, 0.00062, COLOR_TEXT_LIGHT, 4)
	list_lbl.position = Vector3(0.0, -height * 0.14, 0.010)
	list_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	list_lbl.width = (width - 0.08) / list_lbl.pixel_size
	_content_root.add_child(list_lbl)


func show_vrihi_flow_card(
	header_text: String,
	heading: String,
	subheading: String,
	steps: PackedStringArray,
	highlight_eq: String,
	anim_steps: PackedStringArray,
	width: float = 1.24,
	height: float = 1.06
) -> void:
	_ensure_ready()
	clear_board()
	visible = true

	_build_frame(width, height)

	var pip := MeshInstance3D.new()
	var pq := QuadMesh.new()
	pq.size = Vector2(0.012, 0.044)
	pip.mesh = pq
	pip.material_override = _mat_cyan
	pip.position = Vector3(-width * 0.5 + 0.050, height * 0.5 - 0.068, 0.008)
	pip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(pip)

	var hdr := _make_label("FlowHeader", header_text, _ui_font_bold, 46, 0.00062, COLOR_CYAN, 4)
	hdr.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	hdr.position = Vector3(-width * 0.5 + 0.076, height * 0.5 - 0.068, 0.010)
	_content_root.add_child(hdr)

	var div := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(width - 0.08, 0.004)
	div.mesh = dq
	div.material_override = _mat_gold_dim
	div.position = Vector3(0.0, height * 0.5 - 0.118, 0.008)
	div.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(div)

	var title_lbl := _make_label("FlowHeading", heading, _ui_font_bold, 66, 0.00090, COLOR_GOLD, 4)
	title_lbl.position = Vector3(0.0, height * 0.5 - 0.195, 0.010)
	_content_root.add_child(title_lbl)

	var sub_lbl := _make_label("FlowSub", subheading, _ui_font_bold, 42, 0.00062, COLOR_TEXT_MUTED, 4)
	sub_lbl.position = Vector3(0.0, height * 0.5 - 0.258, 0.010)
	_content_root.add_child(sub_lbl)

	# Inner step diagram card with crisp geometric downward arrows (NotoSans lacks U+2193).
	var box_h: float = 0.49
	var box_cy: float = -0.025
	var inner := MeshInstance3D.new()
	var iq := QuadMesh.new()
	iq.size = Vector2(width - 0.12, box_h)
	inner.mesh = iq
	inner.material_override = _mat_card
	inner.position = Vector3(0.0, box_cy, 0.005)
	inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(inner)

	var top_y: float = box_cy + box_h * 0.5 - 0.068
	var step_gap: float = 0.125
	for i: int in steps.size():
		var sy: float = top_y - float(i) * step_gap
		var s_lbl := _make_label("Step_%d" % i, steps[i], _ui_font_bold, 54, 0.00074, COLOR_TEXT_LIGHT, 4)
		s_lbl.position = Vector3(0.0, sy, 0.010)
		_content_root.add_child(s_lbl)
		if i < steps.size() - 1:
			_add_arrow_down(Vector3(0.0, sy - step_gap * 0.5, 0.010), 0.044, COLOR_GOLD)

	var eq_y: float = box_cy - box_h * 0.5 + 0.068
	var eq_lbl := _make_label("FlowEq", highlight_eq, _ui_font_bold, 66, 0.00088, COLOR_CYAN, 4)
	eq_lbl.position = Vector3(0.0, eq_y, 0.010)
	_content_root.add_child(eq_lbl)

	# Bottom animation note strip with geometric right arrows.
	var note_y: float = -height * 0.5 + 0.125
	var note_hdr := _make_label("AnimTitle", "SLICE ANIMATION", _ui_font_bold, 38, 0.00050, COLOR_GOLD, 4)
	note_hdr.position = Vector3(0.0, note_y + 0.042, 0.010)
	_content_root.add_child(note_hdr)

	if anim_steps.size() >= 3:
		var positions_x: Array[float] = [-0.40, -0.02, 0.39]
		for k: int in 3:
			var a_lbl := _make_label("Anim_%d" % k, anim_steps[k], _ui_font_bold, 42, 0.00052, COLOR_TEXT_LIGHT, 4)
			a_lbl.position = Vector3(positions_x[k], note_y - 0.026, 0.010)
			a_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			a_lbl.width = 0.30 / a_lbl.pixel_size
			_content_root.add_child(a_lbl)
		_add_arrow_right(Vector3(-0.225, note_y - 0.026, 0.010), 0.036, COLOR_GOLD)
		_add_arrow_right(Vector3(0.185, note_y - 0.026, 0.010), 0.036, COLOR_GOLD)


func show_animation_note_card(
	header_text: String,
	lines: PackedStringArray,
	width: float = 0.72,
	height: float = 0.36
) -> void:
	_ensure_ready()
	clear_board()
	visible = true

	_build_frame(width, height)

	var hdr := _make_label("NoteHeader", header_text, _ui_font_bold, 38, 0.00054, COLOR_CYAN, 4)
	hdr.position = Vector3(0.0, height * 0.5 - 0.044, 0.010)
	_content_root.add_child(hdr)

	var div := MeshInstance3D.new()
	var dq := QuadMesh.new()
	dq.size = Vector2(width - 0.08, 0.003)
	div.mesh = dq
	div.material_override = _mat_gold_dim
	div.position = Vector3(0.0, height * 0.5 - 0.072, 0.008)
	div.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(div)

	var count: int = lines.size()
	if count <= 0:
		return

	var usable_top: float = height * 0.5 - 0.106
	var usable_bot: float = -height * 0.5 + 0.042
	var step_y: float = (usable_top - usable_bot) / float(maxi(count - 1, 1)) if count > 1 else 0.0
	for i: int in count:
		var ly: float = usable_top - float(i) * step_y if count > 1 else (usable_top + usable_bot) * 0.5
		var lbl := _make_label("NoteLine_%d" % i, lines[i], _ui_font_bold, 44, 0.00056, COLOR_TEXT_LIGHT if i < count - 1 else COLOR_GOLD, 4)
		lbl.position = Vector3(0.0, ly, 0.010)
		lbl.width = (width - 0.06) / lbl.pixel_size
		_content_root.add_child(lbl)
		if i < count - 1:
			_add_arrow_down(Vector3(0.0, ly - step_y * 0.5, 0.010), 0.028, COLOR_GOLD)


func _build_frame(width: float, height: float) -> void:
	var back := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(width, height, 0.026)
	back.mesh = bb
	back.material_override = _mat_bg
	back.position = Vector3(0.0, 0.0, -0.016)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(back)

	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(width + 0.036, 0.014, 0.034)
	var top_r := MeshInstance3D.new()
	top_r.mesh = rail_box
	top_r.material_override = _mat_gold
	top_r.position = Vector3(0.0, height * 0.5 + 0.005, -0.004)
	top_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(top_r)

	var bot_r := MeshInstance3D.new()
	bot_r.mesh = rail_box
	bot_r.material_override = _mat_gold
	bot_r.position = Vector3(0.0, -height * 0.5 - 0.005, -0.004)
	bot_r.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(bot_r)


func _make_label(
	node_name: String,
	text_val: String,
	font_res: Font,
	font_size: int,
	px_size: float,
	color: Color,
	priority: int
) -> Label3D:
	var lbl := Label3D.new()
	lbl.name = node_name
	lbl.text = text_val
	if font_res != null:
		lbl.font = font_res
	lbl.font_size = font_size * 2
	lbl.pixel_size = px_size * 0.52
	lbl.outline_size = 0
	lbl.shaded = false
	lbl.modulate = color
	lbl.render_priority = priority
	lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return lbl


func _add_arrow_down(center: Vector3, length: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw: float = length * 0.14
	var top_y: float = length * 0.5
	var shaft_bot: float = -length * 0.06
	var head_w: float = length * 0.42
	var tip_y: float = -length * 0.5
	# Shaft quad
	_tri(st, Vector3(-hw, top_y, 0.0), Vector3(hw, top_y, 0.0), Vector3(hw, shaft_bot, 0.0), color)
	_tri(st, Vector3(-hw, top_y, 0.0), Vector3(hw, shaft_bot, 0.0), Vector3(-hw, shaft_bot, 0.0), color)
	# Arrow head triangle
	_tri(st, Vector3(-head_w, shaft_bot, 0.0), Vector3(head_w, shaft_bot, 0.0), Vector3(0.0, tip_y, 0.0), color)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = center
	mi.material_override = _make_unshaded(color, 4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(mi)


func _add_arrow_right(center: Vector3, length: float, color: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hh: float = length * 0.14
	var left_x: float = -length * 0.5
	var shaft_r: float = length * 0.06
	var head_h: float = length * 0.42
	var tip_x: float = length * 0.5
	_tri(st, Vector3(left_x, hh, 0.0), Vector3(shaft_r, hh, 0.0), Vector3(shaft_r, -hh, 0.0), color)
	_tri(st, Vector3(left_x, hh, 0.0), Vector3(shaft_r, -hh, 0.0), Vector3(left_x, -hh, 0.0), color)
	_tri(st, Vector3(shaft_r, head_h, 0.0), Vector3(tip_x, 0.0, 0.0), Vector3(shaft_r, -head_h, 0.0), color)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.position = center
	mi.material_override = _make_unshaded(color, 4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_content_root.add_child(mi)


func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, color: Color) -> void:
	st.set_color(color)
	st.add_vertex(a)
	st.set_color(color)
	st.add_vertex(b)
	st.set_color(color)
	st.add_vertex(c)
