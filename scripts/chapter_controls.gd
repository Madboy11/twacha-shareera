class_name ChapterControls
extends Node3D

signal prev_pressed()
signal next_pressed()
signal hub_pressed()
signal explode_toggled(exploded: bool)
signal explode_amount_changed(amount: float)
signal rotate_requested(dir: float)
signal reset_pose_pressed()
signal replay_audio_pressed()
signal mute_toggled(muted: bool)
signal haptic_requested(amplitude: float, duration_sec: float)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")

const DOCK_WIDTH: float = 1.68
const DOCK_HEIGHT: float = 0.295
const BTN_Y: float = 0.010
const BTN_HEIGHT: float = 0.106
const SLIDER_Y: float = -0.092
const SLIDER_WIDTH: float = 1.06
const SLIDER_HEIGHT: float = 0.020

const COLOR_NAVY_BG: Color = Color(0.022, 0.056, 0.125, 1.0)
const COLOR_BTN_IDLE: Color = Color(0.042, 0.106, 0.220, 1.0)
const COLOR_BTN_HOVER: Color = Color(0.088, 0.250, 0.440, 1.0)
const COLOR_BTN_ACTIVE: Color = Color(0.082, 0.260, 0.340, 1.0)
const COLOR_BTN_MUTED: Color = Color(0.240, 0.145, 0.048, 1.0)
const COLOR_BTN_DISABLED: Color = Color(0.026, 0.052, 0.102, 1.0)
const COLOR_BORDER_IDLE: Color = Color(0.24, 0.56, 0.78, 1.0)
const COLOR_BORDER_HOVER: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_BORDER_GOLD: Color = Color(0.92, 0.75, 0.36, 1.0)
const COLOR_BORDER_DIM: Color = Color(0.18, 0.30, 0.46, 1.0)
const COLOR_GOLD: Color = Color(0.92, 0.75, 0.36, 1.0)
const COLOR_GOLD_DIM: Color = Color(0.70, 0.56, 0.28, 1.0)
const COLOR_CYAN: Color = Color(0.32, 0.90, 1.0, 1.0)
const COLOR_TEXT_LIGHT: Color = Color(0.95, 0.97, 1.0, 1.0)
const COLOR_TEXT_MUTED: Color = Color(0.62, 0.78, 0.94, 1.0)
const COLOR_TEXT_DISABLED: Color = Color(0.38, 0.46, 0.56, 1.0)
const COLOR_TRACK_BG: Color = Color(0.075, 0.145, 0.260, 1.0)

const HOVER_LERP_SPEED: float = 16.0
const SLIDER_LERP_SPEED: float = 14.0
const SETTLE_EPS: float = 0.002

@export var enable_keyboard_shortcuts: bool = true

@onready var backing_mesh: MeshInstance3D = $DockRoot/FrameBacking
@onready var top_rail: MeshInstance3D = $DockRoot/TopRail
@onready var bottom_rail: MeshInstance3D = $DockRoot/BottomRail
@onready var header_pip: MeshInstance3D = $DockRoot/HeaderPip
@onready var header_label: Label3D = $DockRoot/HeaderLabel
@onready var chapter_badge: Label3D = $DockRoot/ChapterBadge
@onready var key_hint_label: Label3D = $DockRoot/KeyHintLabel
@onready var buttons_root: Node3D = $DockRoot/ButtonsRoot
@onready var slider_root: Node3D = $DockRoot/SliderRoot

var _ui_font_reg: FontVariation = null
var _ui_font_bold: FontVariation = null

var _mat_backing: StandardMaterial3D = null
var _mat_gold: StandardMaterial3D = null
var _mat_gold_dim: StandardMaterial3D = null
var _mat_cyan: StandardMaterial3D = null
var _mat_btn_idle: StandardMaterial3D = null
var _mat_btn_hover: StandardMaterial3D = null
var _mat_btn_active: StandardMaterial3D = null
var _mat_btn_muted: StandardMaterial3D = null
var _mat_btn_disabled: StandardMaterial3D = null
var _mat_border_idle: StandardMaterial3D = null
var _mat_border_hover: StandardMaterial3D = null
var _mat_border_gold: StandardMaterial3D = null
var _mat_border_dim: StandardMaterial3D = null
var _mat_track_bg: StandardMaterial3D = null

var _buttons: Dictionary = {} # control_id -> Dictionary
var _slider_fill_mesh: MeshInstance3D = null
var _slider_thumb_mesh: MeshInstance3D = null
var _slider_value_label: Label3D = null
var _slider_area: Area3D = null

var _hovered_id: String = ""
var _chapter_index: int = 0
var _chapter_total: int = 12
var _max_chapter_index: int = 11
var _exploded: bool = false
var _explode_amount: float = 0.0
var _slider_visual_amount: float = 0.0
var _muted: bool = false
var _next_custom_label: String = ""
var _is_ready: bool = false
var _is_vr_mode: bool = false


func _ready() -> void:
	_ui_font_reg = ShlokaScrollPanel.build_latin_ui_font(false)
	_ui_font_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_init_materials()
	_build_frame()
	_build_buttons()
	_build_slider()
	_slider_visual_amount = _explode_amount
	_is_ready = true
	_refresh_all_visuals(true)


func _process(delta: float) -> void:
	if not _is_ready:
		return
	var dt: float = clampf(delta, 0.0, 0.1)
	var btn_w: float = 1.0 - exp(-HOVER_LERP_SPEED * dt)
	var sld_w: float = 1.0 - exp(-SLIDER_LERP_SPEED * dt)

	for k: Variant in _buttons.keys():
		var rec: Dictionary = _buttons[k]
		var root_node: Node3D = rec["root"] as Node3D
		var target_scale: float = float(rec.get("target_scale", 1.0))
		if absf(root_node.scale.x - target_scale) > SETTLE_EPS:
			var next_s: float = lerpf(root_node.scale.x, target_scale, btn_w)
			if absf(next_s - target_scale) <= SETTLE_EPS:
				next_s = target_scale
			root_node.scale = Vector3.ONE * next_s
		var target_z: float = float(rec.get("target_z", 0.0))
		if absf(root_node.position.z - target_z) > 0.0004:
			var next_z: float = lerpf(root_node.position.z, target_z, btn_w)
			if absf(next_z - target_z) <= 0.0004:
				next_z = target_z
			root_node.position.z = next_z
		var bg_mat: StandardMaterial3D = rec.get("bg_mat") as StandardMaterial3D
		var border_mat: StandardMaterial3D = rec.get("border_mat") as StandardMaterial3D
		var accent_mat: StandardMaterial3D = rec.get("accent_mat") as StandardMaterial3D
		var lbl: Label3D = rec["label"] as Label3D
		var t_bg: Color = rec.get("target_bg", COLOR_BTN_IDLE) as Color
		var t_bd: Color = rec.get("target_border", COLOR_BORDER_IDLE) as Color
		var t_ac: Color = rec.get("target_accent", COLOR_CYAN) as Color
		var t_lb: Color = rec.get("target_lbl", COLOR_TEXT_LIGHT) as Color
		if bg_mat != null and not bg_mat.albedo_color.is_equal_approx(t_bg):
			bg_mat.albedo_color = bg_mat.albedo_color.lerp(t_bg, btn_w)
		if border_mat != null and not border_mat.albedo_color.is_equal_approx(t_bd):
			border_mat.albedo_color = border_mat.albedo_color.lerp(t_bd, btn_w)
		if accent_mat != null and not accent_mat.albedo_color.is_equal_approx(t_ac):
			accent_mat.albedo_color = accent_mat.albedo_color.lerp(t_ac, btn_w)
		if lbl != null and not lbl.modulate.is_equal_approx(t_lb):
			lbl.modulate = lbl.modulate.lerp(t_lb, btn_w)

	if _slider_fill_mesh != null and _slider_thumb_mesh != null:
		if absf(_slider_visual_amount - _explode_amount) > 0.001:
			_slider_visual_amount = lerpf(_slider_visual_amount, _explode_amount, sld_w)
			if absf(_slider_visual_amount - _explode_amount) <= 0.001:
				_slider_visual_amount = _explode_amount
			_apply_slider_geometry(_slider_visual_amount)
		var thumb_target_s: float = 1.18 if _hovered_id == "explode_slider" else 1.0
		if absf(_slider_thumb_mesh.scale.x - thumb_target_s) > SETTLE_EPS:
			var ns: float = lerpf(_slider_thumb_mesh.scale.x, thumb_target_s, btn_w)
			if absf(ns - thumb_target_s) <= SETTLE_EPS:
				ns = thumb_target_s
			_slider_thumb_mesh.scale = Vector3.ONE * ns


func set_vr_mode(active: bool) -> void:
	_is_vr_mode = active


func _unhandled_input(event: InputEvent) -> void:
	if _is_vr_mode or not enable_keyboard_shortcuts or not is_visible_in_tree():
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo or ke.ctrl_pressed or ke.alt_pressed or ke.meta_pressed:
			return
		var handled: bool = false
		match ke.keycode:
			KEY_N:
				handled = press_button("next")
			KEY_P:
				handled = press_button("prev")
			KEY_H:
				handled = press_button("hub")
			KEY_E:
				handled = press_button("explode")
			KEY_M:
				handled = press_button("mute")
			KEY_SPACE:
				handled = press_button("replay")
			KEY_BRACKETLEFT:
				handled = press_button("rot_left")
			KEY_BRACKETRIGHT:
				handled = press_button("rot_right")
			KEY_0:
				handled = press_button("reset_pose")
		if handled and get_viewport() != null:
			get_viewport().set_input_as_handled()


func set_chapter_state(index: int, total: int, label_text: String = "", max_available_index: int = -1) -> void:
	_chapter_total = maxi(total, 1)
	_chapter_index = clampi(index, 0, _chapter_total - 1)
	_max_chapter_index = _chapter_total - 1 if max_available_index < 0 else clampi(max_available_index, 0, _chapter_total - 1)
	if chapter_badge != null:
		var suffix: String = ("  •  " + label_text.strip_edges()) if not label_text.strip_edges().is_empty() else ""
		chapter_badge.text = "%02d / %02d%s" % [_chapter_index + 1, _chapter_total, suffix]
	_refresh_all_visuals()


func set_next_button_label(text: String) -> void:
	_next_custom_label = text.strip_edges()
	_refresh_all_visuals()


func set_exploded(exploded: bool, emit_sig: bool = false) -> void:
	var target_amount: float = 1.0 if exploded else 0.0
	if _exploded == exploded and is_equal_approx(_explode_amount, target_amount):
		return
	_exploded = exploded
	_explode_amount = target_amount
	_refresh_all_visuals()
	if emit_sig:
		explode_toggled.emit(_exploded)
		explode_amount_changed.emit(_explode_amount)


func set_explode_amount(amount: float, emit_sig: bool = false) -> void:
	var clamped: float = clampf(amount, 0.0, 1.0)
	var was_exploded: bool = _exploded
	_explode_amount = clamped
	_exploded = clamped >= 0.08
	_refresh_all_visuals()
	if emit_sig:
		explode_amount_changed.emit(_explode_amount)
		if was_exploded != _exploded:
			explode_toggled.emit(_exploded)


func set_muted(muted: bool, emit_sig: bool = false) -> void:
	if _muted == muted:
		return
	_muted = muted
	_refresh_all_visuals()
	if emit_sig:
		mute_toggled.emit(_muted)


func is_exploded() -> bool:
	return _exploded


func get_explode_amount() -> float:
	return _explode_amount


func is_muted() -> bool:
	return _muted


func get_button_ids() -> PackedStringArray:
	var ids := PackedStringArray()
	for k: Variant in _buttons.keys():
		ids.append(str(k))
	return ids


func get_hit_areas() -> Array[Area3D]:
	var areas: Array[Area3D] = []
	for k: Variant in _buttons.keys():
		var rec: Dictionary = _buttons[k]
		var a: Area3D = rec.get("area") as Area3D
		if a != null:
			areas.append(a)
	if _slider_area != null:
		areas.append(_slider_area)
	return areas


func set_hovered_button(control_id: String) -> void:
	var clean_id: String = control_id if (_buttons.has(control_id) or control_id == "explode_slider") else ""
	if clean_id == _hovered_id:
		return
	_hovered_id = clean_id
	_refresh_all_visuals()
	if not _hovered_id.is_empty():
		haptic_requested.emit(0.12, 0.020)


func press_button(control_id: String) -> bool:
	match control_id:
		"prev":
			if _chapter_index <= 0:
				return false
			haptic_requested.emit(0.26, 0.042)
			prev_pressed.emit()
			return true
		"next":
			if _chapter_index >= _max_chapter_index:
				return false
			haptic_requested.emit(0.26, 0.042)
			next_pressed.emit()
			return true
		"hub":
			haptic_requested.emit(0.28, 0.045)
			hub_pressed.emit()
			return true
		"explode":
			haptic_requested.emit(0.28, 0.045)
			_exploded = not _exploded
			_explode_amount = 1.0 if _exploded else 0.0
			_refresh_all_visuals()
			explode_toggled.emit(_exploded)
			explode_amount_changed.emit(_explode_amount)
			return true
		"rot_left":
			haptic_requested.emit(0.20, 0.032)
			rotate_requested.emit(-1.0)
			return true
		"rot_right":
			haptic_requested.emit(0.20, 0.032)
			rotate_requested.emit(1.0)
			return true
		"reset_pose":
			haptic_requested.emit(0.24, 0.038)
			reset_pose_pressed.emit()
			return true
		"replay":
			haptic_requested.emit(0.26, 0.042)
			replay_audio_pressed.emit()
			return true
		"mute":
			haptic_requested.emit(0.24, 0.038)
			_muted = not _muted
			_refresh_all_visuals()
			mute_toggled.emit(_muted)
			return true
	return false


func handle_ray_collider(col: Object, clicked: bool, hit_world_pos: Vector3 = Vector3.ZERO) -> bool:
	if not visible or not (col is Area3D):
		return false
	var area := col as Area3D
	if str(area.get_meta("ui_role", "")) != "chapter_control":
		return false
	if not is_ancestor_of(area):
		return false
	var cid: String = str(area.get_meta("control_id", ""))
	if cid.is_empty():
		return false
	set_hovered_button(cid)
	if clicked:
		if cid == "explode_slider":
			_set_slider_from_world_pos(hit_world_pos)
			haptic_requested.emit(0.18, 0.028)
			return true
		return press_button(cid)
	return true


func _set_slider_from_world_pos(world_pos: Vector3) -> void:
	if slider_root == null:
		return
	var local_pos: Vector3 = slider_root.to_local(world_pos)
	var ratio: float = clampf((local_pos.x + SLIDER_WIDTH * 0.5) / SLIDER_WIDTH, 0.0, 1.0)
	set_explode_amount(ratio, true)


func _init_materials() -> void:
	_mat_backing = _make_unshaded(Color(0.016, 0.042, 0.098, 1.0), 0)

	_mat_gold = _make_unshaded(COLOR_GOLD, 2)
	_mat_gold_dim = _make_unshaded(COLOR_GOLD_DIM, 2)
	_mat_cyan = _make_unshaded(COLOR_CYAN, 2)
	_mat_btn_idle = _make_unshaded(COLOR_BTN_IDLE, 2)
	_mat_btn_hover = _make_unshaded(COLOR_BTN_HOVER, 2)
	_mat_btn_active = _make_unshaded(COLOR_BTN_ACTIVE, 2)
	_mat_btn_muted = _make_unshaded(COLOR_BTN_MUTED, 2)
	_mat_btn_disabled = _make_unshaded(COLOR_BTN_DISABLED, 2)
	_mat_border_idle = _make_unshaded(COLOR_BORDER_IDLE, 1)
	_mat_border_hover = _make_unshaded(COLOR_BORDER_HOVER, 1)
	_mat_border_gold = _make_unshaded(COLOR_BORDER_GOLD, 1)
	_mat_border_dim = _make_unshaded(COLOR_BORDER_DIM, 1)
	_mat_track_bg = _make_unshaded(COLOR_TRACK_BG, 2)


func _make_unshaded(color: Color, priority: int) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.albedo_color = color
	mat.render_priority = priority
	return mat


func _build_frame() -> void:
	var back_box := BoxMesh.new()
	back_box.size = Vector3(DOCK_WIDTH, DOCK_HEIGHT, 0.026)
	backing_mesh.mesh = back_box
	backing_mesh.position = Vector3(0.0, 0.0, -0.018)
	backing_mesh.material_override = _mat_backing

	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(DOCK_WIDTH + 0.036, 0.014, 0.034)
	top_rail.mesh = rail_box
	top_rail.position = Vector3(0.0, DOCK_HEIGHT * 0.5 + 0.005, -0.004)
	top_rail.material_override = _mat_gold
	bottom_rail.mesh = rail_box
	bottom_rail.position = Vector3(0.0, -DOCK_HEIGHT * 0.5 - 0.005, -0.004)
	bottom_rail.material_override = _mat_gold

	var pip_q := QuadMesh.new()
	pip_q.size = Vector2(0.010, 0.034)
	header_pip.mesh = pip_q
	header_pip.position = Vector3(-DOCK_WIDTH * 0.5 + 0.044, 0.103, 0.005)
	header_pip.material_override = _mat_cyan

	header_label.font = _ui_font_bold
	header_label.modulate = COLOR_CYAN
	header_label.outline_size = 0
	header_label.render_priority = 4
	header_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	header_label.position = Vector3(-DOCK_WIDTH * 0.5 + 0.066, 0.103, 0.008)

	chapter_badge.font = _ui_font_bold
	chapter_badge.modulate = COLOR_GOLD
	chapter_badge.outline_size = 0
	chapter_badge.render_priority = 4
	chapter_badge.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	chapter_badge.position = Vector3(-0.04, 0.103, 0.008)

	key_hint_label.font = _ui_font_bold
	key_hint_label.modulate = COLOR_TEXT_MUTED
	key_hint_label.outline_size = 0
	key_hint_label.render_priority = 4
	key_hint_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	key_hint_label.position = Vector3(DOCK_WIDTH * 0.5 - 0.042, 0.103, 0.008)


func _build_buttons() -> void:
	var specs: Array[Dictionary] = [
		{"id": "prev", "w": 0.148, "label": "‹ Prev", "key": "[X]"},
		{"id": "hub", "w": 0.126, "label": "Hub", "key": "[B]"},
		{"id": "next", "w": 0.184, "label": "Next ›", "key": "[A]"},
		{"id": "div1", "divider": true},
		{"id": "explode", "w": 0.194, "label": "Explode", "key": "[Y]"},
		{"id": "rot_left", "w": 0.114, "label": "Rot -", "key": "[Grip]"},
		{"id": "rot_right", "w": 0.114, "label": "Rot +", "key": "[Grip]"},
		{"id": "reset_pose", "w": 0.156, "label": "Reset", "key": "[R-Click]"},
		{"id": "div2", "divider": true},
		{"id": "replay", "w": 0.168, "label": "Replay", "key": "[Trigger]"},
		{"id": "mute", "w": 0.168, "label": "Audio ON", "key": "[L-Click]"},
	]

	var gap: float = 0.012
	var div_w: float = 0.018
	var total_row_w: float = 0.0
	for i: int in specs.size():
		var s: Dictionary = specs[i]
		total_row_w += div_w if bool(s.get("divider", false)) else float(s["w"])
		if i < specs.size() - 1:
			total_row_w += gap

	var cursor_x: float = -total_row_w * 0.5
	for s: Dictionary in specs:
		if bool(s.get("divider", false)):
			var div_mesh := MeshInstance3D.new()
			div_mesh.name = str(s["id"])
			var dq := QuadMesh.new()
			dq.size = Vector2(0.004, BTN_HEIGHT * 0.72)
			div_mesh.mesh = dq
			div_mesh.position = Vector3(cursor_x + div_w * 0.5, BTN_Y, 0.006)
			div_mesh.material_override = _mat_gold_dim
			div_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			buttons_root.add_child(div_mesh)
			cursor_x += div_w + gap
			continue

		var cid: String = str(s["id"])
		var w: float = float(s["w"])
		var cx: float = cursor_x + w * 0.5
		cursor_x += w + gap

		var btn := Node3D.new()
		btn.name = "Btn_%s" % cid
		btn.position = Vector3(cx, BTN_Y, 0.0)
		buttons_root.add_child(btn)

		var border_mat: StandardMaterial3D = _make_unshaded(COLOR_BORDER_IDLE, 1)
		var border := MeshInstance3D.new()
		border.name = "Border"
		var bq := QuadMesh.new()
		bq.size = Vector2(w + 0.009, BTN_HEIGHT + 0.009)
		border.mesh = bq
		border.position = Vector3(0.0, 0.0, 0.002)
		border.material_override = border_mat
		border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		btn.add_child(border)

		var bg_mat: StandardMaterial3D = _make_unshaded(COLOR_BTN_IDLE, 2)
		var bg := MeshInstance3D.new()
		bg.name = "Bg"
		var bgq := QuadMesh.new()
		bgq.size = Vector2(w, BTN_HEIGHT)
		bg.mesh = bgq
		bg.position = Vector3(0.0, 0.0, 0.006)
		bg.material_override = bg_mat
		bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		btn.add_child(bg)

		var accent_mat: StandardMaterial3D = _make_unshaded(COLOR_CYAN, 2)
		var accent := MeshInstance3D.new()
		accent.name = "Accent"
		var aq := QuadMesh.new()
		aq.size = Vector2(w - 0.018, 0.007)
		accent.mesh = aq
		accent.position = Vector3(0.0, BTN_HEIGHT * 0.5 - 0.008, 0.009)
		accent.material_override = accent_mat
		accent.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		btn.add_child(accent)

		var lbl := Label3D.new()
		lbl.name = "Label"
		lbl.font = _ui_font_bold
		lbl.font_size = 112
		lbl.pixel_size = 0.00028
		lbl.outline_size = 0
		lbl.shaded = false
		lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		lbl.render_priority = 4
		lbl.text = str(s["label"])
		lbl.position = Vector3(0.0, 0.015, 0.011)
		btn.add_child(lbl)

		var key_lbl := Label3D.new()
		key_lbl.name = "KeyLabel"
		key_lbl.font = _ui_font_bold
		key_lbl.font_size = 84
		key_lbl.pixel_size = 0.00022
		key_lbl.outline_size = 0
		key_lbl.shaded = false
		key_lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		key_lbl.modulate = COLOR_TEXT_MUTED
		key_lbl.render_priority = 4
		key_lbl.text = str(s["key"])
		key_lbl.position = Vector3(0.0, -0.028, 0.011)
		btn.add_child(key_lbl)

		var area := Area3D.new()
		area.name = "HitArea"
		area.position = Vector3(0.0, 0.0, 0.014)
		area.collision_layer = UI_LAYER_BIT
		area.collision_mask = 0
		area.input_ray_pickable = true
		area.set_meta("ui_role", "chapter_control")
		area.set_meta("control_id", cid)

		var col := CollisionShape3D.new()
		col.name = "CollisionShape3D"
		var shape := BoxShape3D.new()
		shape.size = Vector3(w, BTN_HEIGHT, 0.028)
		col.shape = shape
		area.add_child(col)

		area.mouse_entered.connect(func() -> void: set_hovered_button(cid))
		area.mouse_exited.connect(func() -> void:
			if _hovered_id == cid:
				set_hovered_button("")
		)
		area.input_event.connect(func(_cam: Node, ev: InputEvent, _pos: Vector3, _norm: Vector3, _si: int) -> void:
			if ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
					press_button(cid)
		)
		btn.add_child(area)

		_buttons[cid] = {
			"root": btn,
			"border": border,
			"border_mat": border_mat,
			"bg": bg,
			"bg_mat": bg_mat,
			"accent": accent,
			"accent_mat": accent_mat,
			"label": lbl,
			"key_label": key_lbl,
			"area": area,
			"target_scale": 1.0,
			"target_z": 0.0,
			"target_bg": COLOR_BTN_IDLE,
			"target_border": COLOR_BORDER_IDLE,
			"target_accent": COLOR_CYAN,
			"target_lbl": COLOR_TEXT_LIGHT,
		}


func _build_slider() -> void:
	slider_root.position = Vector3(0.0, SLIDER_Y, 0.0)

	var caption := Label3D.new()
	caption.name = "SliderLabel"
	caption.font = _ui_font_bold
	caption.font_size = 96
	caption.pixel_size = 0.00024
	caption.outline_size = 0
	caption.shaded = false
	caption.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	caption.modulate = COLOR_GOLD
	caption.render_priority = 4
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	caption.text = "EXPLODE"
	caption.position = Vector3(-SLIDER_WIDTH * 0.5 - 0.036, 0.0, 0.008)
	slider_root.add_child(caption)

	var track_bg := MeshInstance3D.new()
	track_bg.name = "TrackBg"
	var tq := QuadMesh.new()
	tq.size = Vector2(SLIDER_WIDTH, SLIDER_HEIGHT)
	track_bg.mesh = tq
	track_bg.position = Vector3(0.0, 0.0, 0.005)
	track_bg.material_override = _mat_track_bg
	track_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slider_root.add_child(track_bg)

	_slider_fill_mesh = MeshInstance3D.new()
	_slider_fill_mesh.name = "TrackFill"
	var fq := QuadMesh.new()
	fq.size = Vector2(1.0, SLIDER_HEIGHT)
	_slider_fill_mesh.mesh = fq
	_slider_fill_mesh.position = Vector3(-SLIDER_WIDTH * 0.5, 0.0, 0.008)
	_slider_fill_mesh.material_override = _mat_cyan
	_slider_fill_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slider_root.add_child(_slider_fill_mesh)

	_slider_thumb_mesh = MeshInstance3D.new()
	_slider_thumb_mesh.name = "Thumb"
	var thq := QuadMesh.new()
	thq.size = Vector2(0.034, 0.044)
	_slider_thumb_mesh.mesh = thq
	_slider_thumb_mesh.position = Vector3(-SLIDER_WIDTH * 0.5, 0.0, 0.011)
	_slider_thumb_mesh.material_override = _mat_gold
	_slider_thumb_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slider_root.add_child(_slider_thumb_mesh)

	_slider_value_label = Label3D.new()
	_slider_value_label.name = "SliderValue"
	_slider_value_label.font = _ui_font_bold
	_slider_value_label.font_size = 96
	_slider_value_label.pixel_size = 0.00024
	_slider_value_label.outline_size = 0
	_slider_value_label.shaded = false
	_slider_value_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_slider_value_label.modulate = COLOR_CYAN
	_slider_value_label.render_priority = 4
	_slider_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_slider_value_label.text = "0%"
	_slider_value_label.position = Vector3(SLIDER_WIDTH * 0.5 + 0.036, 0.0, 0.008)
	slider_root.add_child(_slider_value_label)

	_slider_area = Area3D.new()
	_slider_area.name = "SliderHitArea"
	_slider_area.position = Vector3(0.0, 0.0, 0.014)
	_slider_area.collision_layer = UI_LAYER_BIT
	_slider_area.collision_mask = 0
	_slider_area.input_ray_pickable = true
	_slider_area.set_meta("ui_role", "chapter_control")
	_slider_area.set_meta("control_id", "explode_slider")
	var col := CollisionShape3D.new()
	col.name = "CollisionShape3D"
	var shape := BoxShape3D.new()
	shape.size = Vector3(SLIDER_WIDTH + 0.04, 0.056, 0.028)
	col.shape = shape
	_slider_area.add_child(col)
	_slider_area.mouse_entered.connect(func() -> void: set_hovered_button("explode_slider"))
	_slider_area.mouse_exited.connect(func() -> void:
		if _hovered_id == "explode_slider":
			set_hovered_button("")
	)
	_slider_area.input_event.connect(func(_cam: Node, ev: InputEvent, event_pos: Vector3, _norm: Vector3, _si: int) -> void:
		if ev is InputEventMouseButton:
			var mb := ev as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
				_set_slider_from_world_pos(event_pos)
	)
	slider_root.add_child(_slider_area)


func _apply_slider_geometry(val: float) -> void:
	if _slider_fill_mesh == null or _slider_thumb_mesh == null:
		return
	var fill_w: float = maxf(SLIDER_WIDTH * val, 0.004)
	_slider_fill_mesh.scale = Vector3(fill_w, 1.0, 1.0)
	_slider_fill_mesh.position.x = -SLIDER_WIDTH * 0.5 + fill_w * 0.5
	_slider_fill_mesh.visible = val > 0.005
	_slider_thumb_mesh.position.x = -SLIDER_WIDTH * 0.5 + SLIDER_WIDTH * val


func _refresh_all_visuals(instant: bool = false) -> void:
	for k: Variant in _buttons.keys():
		var cid: String = str(k)
		var rec: Dictionary = _buttons[cid]
		var root_node: Node3D = rec["root"] as Node3D
		var bg_mat: StandardMaterial3D = rec["bg_mat"] as StandardMaterial3D
		var border_mat: StandardMaterial3D = rec["border_mat"] as StandardMaterial3D
		var accent_mat: StandardMaterial3D = rec["accent_mat"] as StandardMaterial3D
		var lbl: Label3D = rec["label"] as Label3D

		var disabled: bool = (cid == "prev" and _chapter_index <= 0) or (cid == "next" and _chapter_index >= _max_chapter_index)
		var is_hover: bool = (cid == _hovered_id) and not disabled
		var is_active: bool = (cid == "explode" and _exploded)
		var is_muted_btn: bool = (cid == "mute" and _muted)

		if cid == "explode":
			lbl.text = "Assemble" if _exploded else "Explode"
		elif cid == "mute":
			lbl.text = "MUTED" if _muted else "Audio ON"
		elif cid == "next":
			lbl.text = _next_custom_label if not _next_custom_label.is_empty() else "Next ›"

		var t_bg: Color = COLOR_BTN_IDLE
		var t_bd: Color = COLOR_BORDER_IDLE
		var t_ac: Color = COLOR_CYAN if (cid == "next" or cid == "prev" or cid == "hub") else COLOR_GOLD_DIM
		var t_lb: Color = COLOR_TEXT_LIGHT

		if disabled:
			t_bg = COLOR_BTN_DISABLED
			t_bd = COLOR_BORDER_DIM
			t_ac = COLOR_BORDER_DIM
			t_lb = COLOR_TEXT_DISABLED
		elif is_muted_btn:
			t_bg = COLOR_BTN_HOVER if is_hover else COLOR_BTN_MUTED
			t_bd = COLOR_BORDER_HOVER if is_hover else COLOR_BORDER_GOLD
			t_ac = COLOR_GOLD
			t_lb = COLOR_GOLD
		elif is_active:
			t_bg = COLOR_BTN_HOVER if is_hover else COLOR_BTN_ACTIVE
			t_bd = COLOR_BORDER_HOVER if is_hover else COLOR_BORDER_GOLD
			t_ac = COLOR_GOLD
			t_lb = COLOR_TEXT_LIGHT
		elif is_hover:
			t_bg = COLOR_BTN_HOVER
			t_bd = COLOR_BORDER_HOVER
			t_ac = COLOR_CYAN
			t_lb = COLOR_TEXT_LIGHT

		rec["target_bg"] = t_bg
		rec["target_border"] = t_bd
		rec["target_accent"] = t_ac
		rec["target_lbl"] = t_lb
		rec["target_scale"] = 1.06 if is_hover else 1.0
		rec["target_z"] = 0.008 if is_hover else 0.0

		if instant:
			bg_mat.albedo_color = t_bg
			border_mat.albedo_color = t_bd
			accent_mat.albedo_color = t_ac
			lbl.modulate = t_lb
			root_node.scale = Vector3.ONE * float(rec["target_scale"])
			root_node.position.z = float(rec["target_z"])

	if instant:
		_slider_visual_amount = _explode_amount
		_apply_slider_geometry(_slider_visual_amount)
		if _slider_thumb_mesh != null:
			_slider_thumb_mesh.scale = Vector3.ONE * (1.18 if _hovered_id == "explode_slider" else 1.0)
	if _slider_value_label != null:
		_slider_value_label.text = "%d%%" % int(round(_explode_amount * 100.0))
