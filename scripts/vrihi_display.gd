class_name VrihiDisplay
extends Node3D

signal vrihi_sliced(divisions: int, glow_count: int, grain_count: int)

const VRIHI_GLB_PATH: String = "res://assests/models/generated/vrihi_grain.glb"
const VRIHI_SHADER_PATH: String = "res://shaders/vrihi_division.gdshader"
const UI_FONT_BOLD_PATH: String = "res://assests/fonts/NotoSans-Bold.ttf"
const GRAIN_HEIGHT: float = 0.55

@export var default_divisions: int = 18
@export var default_glow_count: int = 1
@export var default_grain_count: int = 1
@export var auto_rotate_enabled: bool = true
@export var rotate_speed_rad: float = 0.45
@export var show_scale_ruler: bool = true

@onready var grain_holder: Node3D = $GrainHolder
@onready var ruler_mesh_inst: MeshInstance3D = $ScaleRuler
@onready var band_labels_root: Node3D = $BandLabels
@onready var badge_label: Label3D = $FractionBadge/ValueLabel
@onready var note_label: Label3D = $FractionBadge/NoteLabel
@onready var badge_root: Node3D = $FractionBadge

var _grain_primary: Node3D = null
var _grain_secondary: Node3D = null
var _primary_mat: ShaderMaterial = null
var _secondary_mat: ShaderMaterial = null
var _ruler_array_mesh: ArrayMesh = null
var _ruler_mat: StandardMaterial3D = null
var _ui_font: Font = null

var _divisions: int = 18
var _glow_count: int = 1
var _glow_index: int = 0
var _grain_count: int = 1
var _reveal_progress: float = 1.0
var _note_text: String = ""
var _slice_tween: Tween = null
var _scale_tween: Tween = null
var _is_ready: bool = false


func _ready() -> void:
	if ResourceLoader.exists(UI_FONT_BOLD_PATH):
		_ui_font = load(UI_FONT_BOLD_PATH) as Font
	_init_grains()
	_init_ruler()
	if _ui_font != null:
		badge_label.font = _ui_font
		note_label.font = _ui_font
	badge_label.font_size = 88
	badge_label.pixel_size = 0.00074
	badge_label.outline_size = 0
	badge_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	note_label.font_size = 56
	note_label.pixel_size = 0.00046
	note_label.outline_size = 0
	note_label.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_is_ready = true
	set_division_config(default_divisions, default_glow_count, default_grain_count, _note_text)


func _process(delta: float) -> void:
	if auto_rotate_enabled and grain_holder != null:
		grain_holder.rotation.y += rotate_speed_rad * delta


func set_division_config(divisions: int, glow_count: int = 1, grain_count: int = 1, note_text: String = "") -> void:
	_divisions = clampi(divisions, 1, 32)
	_glow_count = clampi(glow_count, 0, _divisions)
	_grain_count = 2 if grain_count >= 2 else 1
	_glow_index = 0 if _glow_count > 0 else -1
	_note_text = note_text

	if not _is_ready:
		default_divisions = _divisions
		default_glow_count = _glow_count
		default_grain_count = _grain_count
		return

	_apply_layout_and_uniforms()
	_rebuild_ruler_and_labels()


func animate_slice_reveal(duration: float = 1.0) -> void:
	if not _is_ready:
		return
	if _slice_tween != null and _slice_tween.is_valid():
		_slice_tween.kill()
		_slice_tween = null
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
		_scale_tween = null

	set_reveal_progress(0.0)
	var dur: float = maxf(duration, 0.15)
	_slice_tween = create_tween()
	_slice_tween.set_trans(Tween.TRANS_CUBIC)
	_slice_tween.set_ease(Tween.EASE_OUT)
	_slice_tween.tween_method(set_reveal_progress, 0.0, 1.0, dur)

	grain_holder.scale = Vector3.ONE * 0.90
	_scale_tween = create_tween()
	_scale_tween.set_trans(Tween.TRANS_BACK)
	_scale_tween.set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(grain_holder, "scale", Vector3.ONE, minf(dur * 0.45, 0.42))

	vrihi_sliced.emit(_divisions, _glow_count, _grain_count)


func snap_reveal_complete() -> void:
	if _slice_tween != null and _slice_tween.is_valid():
		_slice_tween.kill()
		_slice_tween = null
	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
		_scale_tween = null
	if grain_holder != null:
		grain_holder.scale = Vector3.ONE
	set_reveal_progress(1.0)


func set_reveal_progress(t: float) -> void:
	_reveal_progress = clampf(t, 0.0, 1.0)
	if _primary_mat != null:
		_primary_mat.set_shader_parameter("reveal_progress", _reveal_progress)
	if _secondary_mat != null:
		_secondary_mat.set_shader_parameter("reveal_progress", _reveal_progress)


func set_glow_index(index: int) -> void:
	_glow_index = index
	if _primary_mat != null:
		_primary_mat.set_shader_parameter("glow_index", _glow_index)


func set_auto_rotate(enabled: bool) -> void:
	auto_rotate_enabled = enabled


func get_divisions() -> int:
	return _divisions


func get_grain_count() -> int:
	return _grain_count


func get_glow_index() -> int:
	return _glow_index


func get_reveal_progress() -> float:
	return _reveal_progress


func is_secondary_visible() -> bool:
	return _grain_secondary != null and _grain_secondary.visible


func _init_grains() -> void:
	var packed: PackedScene = load(VRIHI_GLB_PATH) as PackedScene
	var shader: Shader = load(VRIHI_SHADER_PATH) as Shader
	if packed == null or shader == null:
		push_error("VrihiDisplay: missing GLB or shader")
		return

	_grain_primary = packed.instantiate() as Node3D
	_grain_primary.name = "GrainPrimary"
	grain_holder.add_child(_grain_primary)
	_primary_mat = _attach_vrihi_shader(_grain_primary, shader)

	_grain_secondary = packed.instantiate() as Node3D
	_grain_secondary.name = "GrainSecondary"
	grain_holder.add_child(_grain_secondary)
	_secondary_mat = _attach_vrihi_shader(_grain_secondary, shader)


func _attach_vrihi_shader(grain_root: Node3D, shader: Shader) -> ShaderMaterial:
	var mi: MeshInstance3D = grain_root.get_node_or_null("Vrihi_Grain") as MeshInstance3D
	if mi == null or mi.mesh == null:
		return null
	var src: StandardMaterial3D = mi.mesh.surface_get_material(0) as StandardMaterial3D
	var sm := ShaderMaterial.new()
	sm.shader = shader
	if src != null:
		sm.set_shader_parameter("albedo_color", src.albedo_color)
		sm.set_shader_parameter("roughness_val", maxf(src.roughness, 0.36))
		sm.set_shader_parameter("normal_strength", src.normal_scale)
		if src.albedo_texture != null:
			sm.set_shader_parameter("albedo_tex", src.albedo_texture)
			sm.set_shader_parameter("use_albedo_tex", true)
		else:
			sm.set_shader_parameter("use_albedo_tex", false)
		if src.normal_enabled and src.normal_texture != null:
			sm.set_shader_parameter("normal_tex", src.normal_texture)
			sm.set_shader_parameter("use_normal_tex", true)
		else:
			sm.set_shader_parameter("use_normal_tex", false)
		if src.roughness_texture != null:
			sm.set_shader_parameter("roughness_tex", src.roughness_texture)
			sm.set_shader_parameter("use_roughness_tex", true)
		else:
			sm.set_shader_parameter("use_roughness_tex", false)
	mi.set_surface_override_material(0, sm)
	return sm


func _init_ruler() -> void:
	_ruler_array_mesh = ArrayMesh.new()
	_ruler_mat = StandardMaterial3D.new()
	_ruler_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ruler_mat.vertex_color_use_as_albedo = true
	_ruler_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_ruler_mat.render_priority = 3
	ruler_mesh_inst.mesh = _ruler_array_mesh
	ruler_mesh_inst.material_override = _ruler_mat
	ruler_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _apply_layout_and_uniforms() -> void:
	if _grain_primary == null or _grain_secondary == null:
		return

	if _grain_count == 2:
		var s: float = 0.78
		_grain_primary.scale = Vector3.ONE * s
		_grain_secondary.scale = Vector3.ONE * s
		# Tips kiss at y = 0.0 matching PDF Scene 11 stacked dual Vrihi reference.
		_grain_primary.position = Vector3(0.0, 0.0, 0.0)
		_grain_secondary.position = Vector3(0.0, -GRAIN_HEIGHT * s, 0.0)
		_grain_secondary.visible = true
	else:
		_grain_primary.scale = Vector3.ONE * 1.18
		_grain_primary.position = Vector3(0.0, -GRAIN_HEIGHT * 1.18 * 0.5, 0.0)
		_grain_secondary.visible = false

	var is_whole_comparison: bool = (_divisions == 1)
	if _primary_mat != null:
		_primary_mat.set_shader_parameter("divisions", float(_divisions))
		_primary_mat.set_shader_parameter("glow_index", -1 if is_whole_comparison else _glow_index)
		_primary_mat.set_shader_parameter("glow_count", 0 if is_whole_comparison else _glow_count)
		_primary_mat.set_shader_parameter("reveal_progress", _reveal_progress)
		_primary_mat.set_shader_parameter("dim_unlit", 0.14 if is_whole_comparison else 0.36)
		_primary_mat.set_shader_parameter("whole_glow_strength", 0.36 if is_whole_comparison else 0.0)

	if _secondary_mat != null:
		_secondary_mat.set_shader_parameter("divisions", 1.0)
		_secondary_mat.set_shader_parameter("glow_index", -1)
		_secondary_mat.set_shader_parameter("glow_count", 0)
		_secondary_mat.set_shader_parameter("reveal_progress", 1.0)
		_secondary_mat.set_shader_parameter("dim_unlit", 0.14)
		_secondary_mat.set_shader_parameter("whole_glow_strength", 0.36)

	if _grain_count == 2:
		badge_label.text = "2 Vrihi"
	elif _divisions == 1:
		badge_label.text = "1 Vrihi"
	else:
		badge_label.text = "%d/%d Vrihi" % [maxi(_glow_count, 1), _divisions]

	note_label.text = _note_text
	note_label.visible = not _note_text.is_empty()
	var top_y: float = GRAIN_HEIGHT * (0.78 if _grain_count == 2 else 0.59)
	badge_root.position = Vector3(0.0, top_y + 0.12, 0.0)


func _rebuild_ruler_and_labels() -> void:
	for c in band_labels_root.get_children():
		c.queue_free()
	_ruler_array_mesh.clear_surfaces()
	ruler_mesh_inst.visible = show_scale_ruler
	band_labels_root.visible = show_scale_ruler
	if not show_scale_ruler:
		return

	var s: float = 0.78 if _grain_count == 2 else 1.18
	var top_y: float = GRAIN_HEIGHT * s if _grain_count == 2 else GRAIN_HEIGHT * s * 0.5
	var bot_y: float = -GRAIN_HEIGHT * s if _grain_count == 2 else -GRAIN_HEIGHT * s * 0.5
	var rx: float = 0.145 if _grain_count == 2 else 0.135

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var col_rail := Color(0.56, 0.82, 0.96, 1.0)
	var col_gold := Color(1.0, 0.82, 0.28, 1.0)

	# Vertical spine + end caps.
	_add_ruler_seg(st, Vector3(rx, bot_y, 0.0), Vector3(rx, top_y, 0.0), 0.0032, col_rail)
	_add_ruler_seg(st, Vector3(rx - 0.024, top_y, 0.0), Vector3(rx + 0.012, top_y, 0.0), 0.0034, col_gold)
	_add_ruler_seg(st, Vector3(rx - 0.024, bot_y, 0.0), Vector3(rx + 0.012, bot_y, 0.0), 0.0034, col_rail)

	if _divisions > 1 and _grain_count == 1:
		var span: float = top_y - bot_y
		var band_h: float = span / float(_divisions)
		# Show tick marks at every slice boundary + compact numbered labels matching PDF Vrihi graphic.
		for k in range(_divisions + 1):
			var y: float = top_y - float(k) * band_h
			var is_g_edge: bool = (k <= _glow_count)
			_add_ruler_seg(st, Vector3(rx - 0.018, y, 0.0), Vector3(rx + 0.006, y, 0.0), 0.0028 if is_g_edge else 0.0020, col_gold if is_g_edge else col_rail)

		var label_step: int = 1 if _divisions <= 18 else 2
		for idx in _divisions:
			if idx != 0 and (idx % label_step != 0) and idx != _divisions - 1:
				continue
			var mid_y: float = top_y - (float(idx) + 0.5) * band_h
			var lbl := Label3D.new()
			lbl.text = str(idx + 1)
			if _ui_font != null:
				lbl.font = _ui_font
			var is_lit: bool = (idx >= _glow_index and idx < _glow_index + _glow_count)
			lbl.font_size = 64 if is_lit else 50
			lbl.pixel_size = (0.00048 if _divisions <= 12 else 0.00040)
			lbl.outline_size = 0
			lbl.shaded = false
			lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			lbl.modulate = col_gold if is_lit else Color(0.84, 0.90, 0.96, 0.92)
			lbl.render_priority = 4
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.position = Vector3(rx + 0.020, mid_y, 0.0)
			band_labels_root.add_child(lbl)
	elif _grain_count == 2:
		# Mark the junction between the two stacked grains.
		_add_ruler_seg(st, Vector3(rx - 0.026, 0.0, 0.0), Vector3(rx + 0.014, 0.0, 0.0), 0.0038, col_gold)
		for idx in 2:
			var lbl := Label3D.new()
			lbl.text = "Grain %d" % (idx + 1)
			if _ui_font != null:
				lbl.font = _ui_font
			lbl.font_size = 56
			lbl.pixel_size = 0.00048
			lbl.outline_size = 0
			lbl.shaded = false
			lbl.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			lbl.modulate = col_gold
			lbl.render_priority = 4
			lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			lbl.position = Vector3(rx + 0.024, (0.5 - float(idx)) * GRAIN_HEIGHT * s, 0.0)
			band_labels_root.add_child(lbl)

	st.commit(_ruler_array_mesh)


func _add_ruler_seg(st: SurfaceTool, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var seg: Vector3 = b - a
	var seg_len: float = seg.length()
	if seg_len < 0.0005:
		return
	var dir: Vector3 = seg / seg_len
	var side: Vector3 = dir.cross(Vector3(0.0, 0.0, 1.0)).normalized() * (width * 0.5)
	st.set_color(color)
	st.add_vertex(a - side)
	st.set_color(color)
	st.add_vertex(a + side)
	st.set_color(color)
	st.add_vertex(b + side)
	st.set_color(color)
	st.add_vertex(a - side)
	st.set_color(color)
	st.add_vertex(b + side)
	st.set_color(color)
	st.add_vertex(b - side)
