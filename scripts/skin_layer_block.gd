class_name SkinLayerBlock
extends Node3D

signal layer_picked(index: int)
signal interaction_event(event_id: String, payload: Dictionary)
signal summary_layer_lit(index: int)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")
const SKIN_GLB_PATH: String = "res://assests/models/generated/skin_layers_block.glb"
const FORCEPS_GLB_PATH: String = "res://assests/models/generated/surgical_forceps.glb"
const FOCUS_GHOST_SHADER_PATH: String = "res://shaders/skin_layer_focus.gdshader"
const OPAQUE_SHADER_PATH: String = "res://shaders/skin_layer_opaque.gdshader"
const UI_FONT_BOLD_PATH: String = "res://assests/fonts/NotoSans-Bold.ttf"

const LAYER_MESH_NAMES: Array[String] = [
	"Layer_01_Avabhasini",
	"Layer_02_Lohita",
	"Layer_03_Shweta",
	"Layer_04_Tamra",
	"Layer_05_Vedini",
	"Layer_06_Rohini",
	"Layer_07_Mamsadhara",
]

const LAYER_NAMES: Array[String] = [
	"Avabhasini",
	"Lohita",
	"Shweta",
	"Tamra",
	"Vedini",
	"Rohini",
	"Mamsadhara",
]

# Parent layer index (0-based) for each anatomical detail mesh in skin_layers_block.glb.
const DETAIL_PARENT_LAYER: Dictionary = {
	"Detail_HairFollicle": 0,
	"Detail_SebaceousGland": 3,
	"Detail_Nerves": 4,
	"Detail_Vessels": 5,
	"Detail_SweatGland": 5,
	"Detail_Adipose": 6,
	"Detail_MuscleBase": 6,
}

# Upward explode offsets (+Y meters) at explode = 1.0 (bottom layer anchored at 0).
const EXPLODE_OFFSETS_Y: Array[float] = [0.60, 0.49, 0.38, 0.27, 0.17, 0.08, 0.00]

# Forceps appear only on Layers 1, 3, and 6 (0-based: 0, 2, 5), matching PDF p. 6, 11, 18.
const FORCEPS_LAYER_INDICES: Array[int] = [0, 2, 5]

const TAG_X: float = -0.78
const TAG_Z: float = 0.32
const TAG_SIZE: Vector2 = Vector2(0.36, 0.068)
const TAG_MIN_SPACING_Y: float = 0.082
const CORNER_Z_SIGN: float = 1.0

@export_range(0.0, 1.0, 0.01) var default_explode: float = 0.0
@export var default_focus_layer: int = -1
@export var near_enter_distance: float = 1.65
@export var near_exit_distance: float = 2.05
@export var show_tags: bool = true
@export var show_forceps_on_focus: bool = true

@onready var model_pivot: Node3D = $ModelPivot
@onready var layers_container: Node3D = $ModelPivot/LayersContainer
@onready var forceps_pivot: Node3D = $ModelPivot/ForcepsPivot
@onready var tags_root: Node3D = $ModelPivot/LayerTags
@onready var leader_mesh_inst: MeshInstance3D = $ModelPivot/LeaderLines

var _ghost_shader: Shader = null
var _opaque_shader: Shader = null
var _ui_font: Font = null

var _layer_groups: Array[Node3D] = []
var _layer_slab_meshes: Array[MeshInstance3D] = []
var _layer_rest_y_center: Array[float] = []
var _layer_rest_y_min: Array[float] = []
var _layer_rest_y_max: Array[float] = []
var _layer_slab_half_x: float = 0.3588
var _layer_slab_half_z: float = 0.3588

# Per-layer list of dictionaries: {mesh, surface_idx, opaque_mat, ghost_mat, is_nerve}
var _layer_surface_mats: Array[Array] = []

var _layer_current_offset_y: Array[float] = []
var _layer_peel_amount: Array[float] = []
var _layer_summary_glow: Array[float] = []

var _tag_roots: Array[Node3D] = []
var _tag_bg_mats: Array[StandardMaterial3D] = []
var _tag_border_mats: Array[StandardMaterial3D] = []
var _tag_labels: Array[Label3D] = []
var _tag_dot_mats: Array[StandardMaterial3D] = []
var _tag_current_y: Array[float] = []

var _forceps_root: Node3D = null
var _forceps_left_blade: MeshInstance3D = null
var _forceps_right_blade: MeshInstance3D = null
var _forceps_left_base_pos: Vector3 = Vector3.ZERO
var _forceps_right_base_pos: Vector3 = Vector3.ZERO
var _forceps_layer_idx: int = -1
var _forceps_slide_t: float = 0.0
var _forceps_pinch_t: float = 0.0
var _forceps_anim_time: float = 0.0

var _leader_array_mesh: ArrayMesh = null
var _leader_mat: StandardMaterial3D = null
var _bracket_mesh_inst: MeshInstance3D = null
var _bracket_array_mesh: ArrayMesh = null
var _bracket_mat: StandardMaterial3D = null

var _explode_t: float = 0.0
var _explode_was_open: bool = false
var _focus_layer: int = -1
var _hovered_layer: int = -1
var _summary_active: bool = false
var _summary_highlight_all: bool = false
var _summary_loop: bool = false
var _summary_step_duration: float = 0.55
var _summary_active_idx: int = -1

var _explode_tween: Tween = null
var _peel_tween: Tween = null
var _forceps_tween: Tween = null
var _summary_tween: Tween = null

var _is_near: bool = false
var _accum_rot_rad: float = 0.0
var _lines_dirty: bool = true
var _is_ready: bool = false

const COLOR_TAG_IDLE_BG: Color = Color(0.032, 0.072, 0.145, 1.0)
const COLOR_TAG_IDLE_BORDER: Color = Color(0.32, 0.62, 0.84, 1.0)
const COLOR_TAG_ACTIVE_BG: Color = Color(0.06, 0.34, 0.24, 1.0)
const COLOR_TAG_ACTIVE_BORDER: Color = Color(0.24, 1.0, 0.68, 1.0)
const COLOR_TAG_HOVER_BG: Color = Color(0.08, 0.18, 0.32, 1.0)
const COLOR_TAG_HOVER_BORDER: Color = Color(0.42, 0.90, 1.0, 1.0)
const COLOR_TAG_TAMRA_BG: Color = Color(0.30, 0.14, 0.06, 1.0)
const COLOR_TAG_TAMRA_BORDER: Color = Color(1.0, 0.62, 0.28, 1.0)
const COLOR_ACTIVE_EMERALD: Color = Color(0.18, 0.98, 0.66, 1.0)
const COLOR_TAMRA_COPPER: Color = Color(0.98, 0.54, 0.22, 1.0)
const COLOR_VEDINI_PULSE: Color = Color(1.0, 0.84, 0.26, 1.0)
const COLOR_SUMMARY_CYAN: Color = Color(0.24, 0.92, 1.0, 1.0)


func _ready() -> void:
	_ghost_shader = load(FOCUS_GHOST_SHADER_PATH) as Shader
	_opaque_shader = load(OPAQUE_SHADER_PATH) as Shader
	if ResourceLoader.exists(UI_FONT_BOLD_PATH):
		_ui_font = load(UI_FONT_BOLD_PATH) as Font

	_init_line_and_bracket_meshes()
	_build_skin_layers()
	_build_forceps()
	_build_layer_tags()

	_is_ready = true
	tags_root.visible = show_tags
	leader_mesh_inst.visible = show_tags

	set_explode(default_explode, false)
	set_focus_layer(default_focus_layer)
	_apply_transforms_and_shaders()
	_rebuild_dynamic_lines()


func _process(delta: float) -> void:
	if not _is_ready:
		return

	if _forceps_layer_idx >= 0 and _forceps_root != null and forceps_pivot.visible:
		_forceps_anim_time += delta
		var gentle_lift: float = sin(_forceps_anim_time * 2.1) * 0.005 * _forceps_slide_t
		_update_forceps_transform(gentle_lift)
		_lines_dirty = true

	if _lines_dirty:
		_rebuild_dynamic_lines()
		_lines_dirty = false


func set_explode(t: float, animate: bool = true) -> void:
	var target: float = clampf(t, 0.0, 1.0)
	if _explode_tween != null and _explode_tween.is_valid():
		_explode_tween.kill()
		_explode_tween = null

	if not _is_ready:
		default_explode = target
		_explode_t = target
		return

	var prev_open: bool = _explode_was_open
	if animate:
		_explode_tween = create_tween()
		_explode_tween.set_trans(Tween.TRANS_CUBIC)
		_explode_tween.set_ease(Tween.EASE_IN_OUT)
		_explode_tween.tween_method(_apply_explode_value, _explode_t, target, 0.58)
	else:
		_apply_explode_value(target)

	if target >= 0.35 and not prev_open:
		_explode_was_open = true
		interaction_event.emit("explode_open", {"explode": target})
	elif target <= 0.12 and prev_open:
		_explode_was_open = false
		interaction_event.emit("explode_close", {"explode": target})


func set_focus_layer(layer_idx: int) -> void:
	var clamped: int = -1 if layer_idx < 0 else clampi(layer_idx, 0, LAYER_NAMES.size() - 1)
	var changed: bool = (clamped != _focus_layer)
	_focus_layer = clamped

	if not _is_ready:
		default_focus_layer = clamped
		return

	_summary_active = false
	_summary_highlight_all = false
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
		_summary_tween = null
	for i in LAYER_NAMES.size():
		_layer_summary_glow[i] = 0.0

	_apply_material_states()
	_update_tag_styles()
	_lines_dirty = true

	if show_forceps_on_focus and clamped in FORCEPS_LAYER_INDICES:
		set_forceps_for_layer(clamped, false)
	else:
		set_forceps_for_layer(-1, true)

	if changed and clamped >= 0:
		interaction_event.emit("layer_isolated", {
			"layer_index": clamped,
			"layer_name": LAYER_NAMES[clamped],
		})


func play_peel_animation(layer_idx: int, instant: bool = false) -> void:
	if not _is_ready:
		return
	var clamped: int = clampi(layer_idx, 0, LAYER_NAMES.size() - 1)

	if _peel_tween != null and _peel_tween.is_valid():
		_peel_tween.kill()
		_peel_tween = null

	for i in LAYER_NAMES.size():
		if i != clamped:
			_layer_peel_amount[i] = 0.0

	if clamped in FORCEPS_LAYER_INDICES:
		set_forceps_for_layer(clamped, instant)
	else:
		set_forceps_for_layer(-1, true)

	if instant:
		_layer_peel_amount[clamped] = 1.0
		_forceps_slide_t = 1.0 if clamped in FORCEPS_LAYER_INDICES else 0.0
		_forceps_pinch_t = 1.0 if clamped in FORCEPS_LAYER_INDICES else 0.0
		_apply_layer_transforms()
		_update_forceps_transform(0.0)
		_lines_dirty = true
		return

	_layer_peel_amount[clamped] = 0.0
	_peel_tween = create_tween()
	_peel_tween.set_trans(Tween.TRANS_CUBIC)
	_peel_tween.set_ease(Tween.EASE_OUT)
	_peel_tween.tween_method(func(val: float) -> void:
		_layer_peel_amount[clamped] = val
		_apply_layer_transforms()
		_update_forceps_transform(0.0)
		_lines_dirty = true
	, 0.0, 1.0, 0.65)


func set_forceps_for_layer(layer_idx: int, instant: bool = false) -> void:
	if _forceps_tween != null and _forceps_tween.is_valid():
		_forceps_tween.kill()
		_forceps_tween = null

	var should_show: bool = (layer_idx in FORCEPS_LAYER_INDICES)
	if not should_show:
		_forceps_layer_idx = -1
		_forceps_slide_t = 0.0
		_forceps_pinch_t = 0.0
		for i in LAYER_NAMES.size():
			_layer_peel_amount[i] = 0.0
		if forceps_pivot != null:
			forceps_pivot.visible = false
		if _is_ready:
			_apply_layer_transforms()
			_lines_dirty = true
		return

	_forceps_layer_idx = layer_idx
	_forceps_anim_time = 0.0
	if forceps_pivot != null:
		forceps_pivot.visible = true

	if instant:
		_forceps_slide_t = 1.0
		_forceps_pinch_t = 1.0
		_layer_peel_amount[layer_idx] = 1.0
		_apply_layer_transforms()
		_update_forceps_transform(0.0)
		_lines_dirty = true
		return

	_forceps_slide_t = 0.0
	_forceps_pinch_t = 0.0
	_forceps_tween = create_tween()
	_forceps_tween.set_trans(Tween.TRANS_CUBIC)
	_forceps_tween.set_ease(Tween.EASE_OUT)
	_forceps_tween.tween_method(func(v: float) -> void:
		_forceps_slide_t = v
		_forceps_pinch_t = smoothstep(0.45, 0.95, v)
		_layer_peel_amount[layer_idx] = smoothstep(0.55, 1.0, v)
		_apply_layer_transforms()
		_update_forceps_transform(0.0)
		_lines_dirty = true
	, 0.0, 1.0, 0.72)


func start_summary_sequence(step_duration: float = 0.55, loop: bool = false) -> void:
	if not _is_ready:
		return
	stop_summary_sequence()
	_summary_active = true
	_summary_highlight_all = false
	_summary_loop = loop
	_summary_step_duration = maxf(step_duration, 0.12)
	_summary_active_idx = -1
	_focus_layer = -1
	set_forceps_for_layer(-1, true)
	set_explode(0.0, true)

	for i in LAYER_NAMES.size():
		_layer_summary_glow[i] = 0.0
	_apply_material_states()
	_update_tag_styles()
	_lines_dirty = true

	_queue_summary_cycle()


func _queue_summary_cycle() -> void:
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
		_summary_tween = null
	_summary_tween = create_tween()
	for i in LAYER_NAMES.size():
		_summary_tween.tween_callback(_set_summary_step.bind(i))
		_summary_tween.tween_interval(_summary_step_duration)
	_summary_tween.tween_callback(_finish_summary_sequence)
	if _summary_loop:
		_summary_tween.tween_interval(_summary_step_duration * 1.15)
		_summary_tween.tween_callback(func() -> void:
			if _summary_active and _summary_loop:
				_summary_highlight_all = false
				_queue_summary_cycle()
		)


func jump_summary_step(idx: int) -> void:
	if not _is_ready:
		return
	_summary_active = true
	_summary_highlight_all = false
	_set_summary_step(clampi(idx, 0, LAYER_NAMES.size() - 1))


func get_summary_active_layer() -> int:
	return _summary_active_idx


func stop_summary_sequence() -> void:
	if _summary_tween != null and _summary_tween.is_valid():
		_summary_tween.kill()
		_summary_tween = null
	_summary_active = false
	_summary_highlight_all = false
	_summary_loop = false
	_summary_active_idx = -1
	for i in LAYER_NAMES.size():
		_layer_summary_glow[i] = 0.0
	if _is_ready:
		_apply_material_states()
		_update_tag_styles()
		_lines_dirty = true


func set_player_head_position(pos: Vector3) -> void:
	var center: Vector3 = get_block_center()
	var dist: float = pos.distance_to(center)
	if not _is_near and dist <= near_enter_distance:
		_is_near = true
		interaction_event.emit("enter_near", {
			"distance": dist,
			"layer_index": _focus_layer,
		})
	elif _is_near and dist >= near_exit_distance:
		_is_near = false
		interaction_event.emit("leave_near", {
			"distance": dist,
			"layer_index": _focus_layer,
		})


func rotate_inspect(delta_yaw: float) -> void:
	if model_pivot == null:
		return
	model_pivot.rotation.y += delta_yaw
	_accum_rot_rad += absf(delta_yaw)
	if _accum_rot_rad >= 0.12:
		_accum_rot_rad = 0.0
		interaction_event.emit("rotate_inspect", {
			"delta_yaw": delta_yaw,
			"yaw": model_pivot.rotation.y,
		})


func set_hovered_layer(layer_idx: int) -> void:
	var clamped: int = -1 if layer_idx < 0 else clampi(layer_idx, 0, LAYER_NAMES.size() - 1)
	if clamped == _hovered_layer:
		return
	_hovered_layer = clamped
	if _is_ready:
		_update_tag_styles()


func set_tags_visible(is_visible: bool) -> void:
	show_tags = is_visible
	if _is_ready:
		tags_root.visible = show_tags
		leader_mesh_inst.visible = show_tags


func get_layer_count() -> int:
	return LAYER_NAMES.size()


func get_layer_names() -> PackedStringArray:
	return PackedStringArray(LAYER_NAMES)


func get_focus_layer() -> int:
	return _focus_layer


func get_explode() -> float:
	return _explode_t


func is_forceps_visible() -> bool:
	return forceps_pivot != null and forceps_pivot.visible and _forceps_layer_idx >= 0


func get_forceps_layer() -> int:
	return _forceps_layer_idx


func get_block_center() -> Vector3:
	return global_position + Vector3(0.0, 0.34 + _explode_t * 0.28, 0.0)


func pick_layer(layer_idx: int) -> void:
	if layer_idx < 0 or layer_idx >= LAYER_NAMES.size():
		return
	layer_picked.emit(layer_idx)


func _set_summary_step(idx: int) -> void:
	_summary_active_idx = idx
	_summary_highlight_all = false
	for j in LAYER_NAMES.size():
		_layer_summary_glow[j] = 1.45 if j == idx else (0.28 if j < idx else 0.0)
	_apply_material_states()
	_update_tag_styles(idx)
	_lines_dirty = true
	summary_layer_lit.emit(idx)
	interaction_event.emit("summary_step", {
		"layer_index": idx,
		"layer_name": LAYER_NAMES[idx],
	})


func _finish_summary_sequence() -> void:
	_summary_active_idx = -1
	_summary_highlight_all = true
	for j in LAYER_NAMES.size():
		_layer_summary_glow[j] = 0.42
	_apply_material_states()
	_update_tag_styles(-1)
	_lines_dirty = true
	summary_layer_lit.emit(-1)
	interaction_event.emit("summary_complete", {})


func _init_line_and_bracket_meshes() -> void:
	_leader_array_mesh = ArrayMesh.new()
	_leader_mat = StandardMaterial3D.new()
	_leader_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_leader_mat.vertex_color_use_as_albedo = true
	_leader_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_leader_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_leader_mat.render_priority = 3
	leader_mesh_inst.mesh = _leader_array_mesh
	leader_mesh_inst.material_override = _leader_mat
	leader_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_bracket_mesh_inst = MeshInstance3D.new()
	_bracket_mesh_inst.name = "FocusBrackets"
	_bracket_array_mesh = ArrayMesh.new()
	_bracket_mat = StandardMaterial3D.new()
	_bracket_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_bracket_mat.vertex_color_use_as_albedo = true
	_bracket_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_bracket_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_bracket_mat.render_priority = 4
	_bracket_mesh_inst.mesh = _bracket_array_mesh
	_bracket_mesh_inst.material_override = _bracket_mat
	_bracket_mesh_inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_pivot.add_child(_bracket_mesh_inst)


func _build_skin_layers() -> void:
	var packed: PackedScene = load(SKIN_GLB_PATH) as PackedScene
	if packed == null:
		push_error("SkinLayerBlock: missing GLB at %s" % SKIN_GLB_PATH)
		return
	var glb_root: Node = packed.instantiate()

	_layer_groups.clear()
	_layer_slab_meshes.clear()
	_layer_surface_mats.clear()
	_layer_rest_y_center.clear()
	_layer_rest_y_min.clear()
	_layer_rest_y_max.clear()
	_layer_current_offset_y.clear()
	_layer_peel_amount.clear()
	_layer_summary_glow.clear()

	for i in LAYER_NAMES.size():
		var group := Node3D.new()
		group.name = "LayerGroup_%02d_%s" % [i + 1, LAYER_NAMES[i]]
		layers_container.add_child(group)
		_layer_groups.append(group)
		_layer_surface_mats.append([])
		_layer_rest_y_center.append(0.3)
		_layer_rest_y_min.append(0.25)
		_layer_rest_y_max.append(0.35)
		_layer_current_offset_y.append(0.0)
		_layer_peel_amount.append(0.0)
		_layer_summary_glow.append(0.0)

	var source_nodes: Array[Node] = []
	for c in glb_root.get_children():
		source_nodes.append(c)

	for node in source_nodes:
		if not (node is MeshInstance3D):
			continue
		var mi: MeshInstance3D = node as MeshInstance3D
		var target_layer: int = _resolve_layer_index(mi.name)
		if target_layer < 0:
			continue

		glb_root.remove_child(mi)
		mi.owner = null
		_layer_groups[target_layer].add_child(mi)
		mi.transform = Transform3D.IDENTITY

		var is_slab: bool = (mi.name == LAYER_MESH_NAMES[target_layer])
		if is_slab:
			if _layer_slab_meshes.size() <= target_layer:
				_layer_slab_meshes.resize(LAYER_NAMES.size())
			_layer_slab_meshes[target_layer] = mi
			var aabb: AABB = mi.get_aabb()
			_layer_rest_y_min[target_layer] = aabb.position.y
			_layer_rest_y_max[target_layer] = aabb.end.y
			_layer_rest_y_center[target_layer] = aabb.get_center().y
			_layer_slab_half_x = maxf(absf(aabb.position.x), absf(aabb.end.x))
			_layer_slab_half_z = maxf(absf(aabb.position.z), absf(aabb.end.z))
			_attach_slab_hitbox(_layer_groups[target_layer], target_layer, aabb)

		_duplicate_and_wrap_materials(mi, target_layer)

	glb_root.free()


func _resolve_layer_index(mesh_name: String) -> int:
	for i in LAYER_MESH_NAMES.size():
		if mesh_name == LAYER_MESH_NAMES[i]:
			return i
	if DETAIL_PARENT_LAYER.has(mesh_name):
		return int(DETAIL_PARENT_LAYER[mesh_name])
	return -1


func _duplicate_and_wrap_materials(mi: MeshInstance3D, layer_idx: int) -> void:
	if mi.mesh == null:
		return
	var is_nerve: bool = (mi.name == "Detail_Nerves")
	var surf_count: int = mi.mesh.get_surface_count()
	for s in surf_count:
		var src_raw: Material = mi.mesh.surface_get_material(s)
		var src_std: StandardMaterial3D = src_raw.duplicate() as StandardMaterial3D if src_raw is StandardMaterial3D else StandardMaterial3D.new()
		var opaque_mat: ShaderMaterial = _build_layer_shader_mat(_opaque_shader, src_std, is_nerve, 0)
		var ghost_mat: ShaderMaterial = _build_layer_shader_mat(_ghost_shader, src_std, is_nerve, -12 + (6 - layer_idx))
		mi.set_surface_override_material(s, opaque_mat)
		_layer_surface_mats[layer_idx].append({
			"mesh": mi,
			"surface_idx": s,
			"opaque_mat": opaque_mat,
			"ghost_mat": ghost_mat,
			"is_nerve": is_nerve,
		})


func _build_layer_shader_mat(shader: Shader, src: StandardMaterial3D, is_nerve: bool, priority: int) -> ShaderMaterial:
	var sm := ShaderMaterial.new()
	sm.shader = shader
	sm.render_priority = priority

	sm.set_shader_parameter("albedo_color", src.albedo_color)
	sm.set_shader_parameter("roughness_val", src.roughness)
	sm.set_shader_parameter("metallic_val", src.metallic)
	sm.set_shader_parameter("normal_strength", src.normal_scale)
	sm.set_shader_parameter("uv_scale", Vector2(src.uv1_scale.x, src.uv1_scale.y))
	sm.set_shader_parameter("uv_offset", Vector2(src.uv1_offset.x, src.uv1_offset.y))
	sm.set_shader_parameter("is_nerve_detail", is_nerve)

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

	if src.ao_enabled and src.ao_texture != null:
		sm.set_shader_parameter("ao_tex", src.ao_texture)
		sm.set_shader_parameter("use_ao_tex", true)
	else:
		sm.set_shader_parameter("use_ao_tex", false)

	var mat_name: String = src.resource_name.to_lower()
	var is_tissue_slab: bool = ("layer_" in mat_name) or ("adipose" in mat_name) or ("muscle" in mat_name) or ("sheath" in mat_name)
	sm.set_shader_parameter("sss_strength", 0.26 if is_tissue_slab else 0.14)
	sm.set_shader_parameter("coat_sheen", 0.24 if ("rohini" in mat_name or "lohita" in mat_name or "avabhasini" in mat_name or "artery" in mat_name or "vein" in mat_name or "sweat" in mat_name) else 0.16)

	return sm


func _attach_slab_hitbox(parent_group: Node3D, layer_idx: int, aabb: AABB) -> void:
	var area := Area3D.new()
	area.name = "SlabHitArea"
	area.collision_layer = UI_LAYER_BIT
	area.collision_mask = 0
	area.monitoring = false
	area.monitorable = true
	area.set_meta("layer_index", layer_idx)
	area.input_event.connect(_on_area_input_event.bind(layer_idx))
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(aabb.size.x, maxf(aabb.size.y, 0.042), aabb.size.z)
	cs.shape = box
	cs.position = aabb.get_center()
	area.add_child(cs)
	parent_group.add_child(area)


func _build_forceps() -> void:
	var packed: PackedScene = load(FORCEPS_GLB_PATH) as PackedScene
	if packed == null:
		push_error("SkinLayerBlock: missing forceps GLB at %s" % FORCEPS_GLB_PATH)
		return
	_forceps_root = packed.instantiate() as Node3D
	_forceps_root.scale = Vector3.ONE * 1.56
	forceps_pivot.add_child(_forceps_root)
	forceps_pivot.visible = false

	_forceps_left_blade = _forceps_root.get_node_or_null("Forceps_LeftBlade") as MeshInstance3D
	_forceps_right_blade = _forceps_root.get_node_or_null("Forceps_RightBlade") as MeshInstance3D
	if _forceps_left_blade != null:
		_forceps_left_base_pos = _forceps_left_blade.position
	if _forceps_right_blade != null:
		_forceps_right_base_pos = _forceps_right_blade.position


func _build_layer_tags() -> void:
	_tag_roots.clear()
	_tag_bg_mats.clear()
	_tag_border_mats.clear()
	_tag_labels.clear()
	_tag_dot_mats.clear()
	_tag_current_y.clear()

	var quad := QuadMesh.new()
	quad.size = TAG_SIZE
	var border_quad := QuadMesh.new()
	border_quad.size = TAG_SIZE + Vector2(0.014, 0.012)
	var dot_mesh := SphereMesh.new()
	dot_mesh.radius = 0.011
	dot_mesh.height = 0.022
	dot_mesh.radial_segments = 12
	dot_mesh.rings = 6
	var hit_box := BoxShape3D.new()
	hit_box.size = Vector3(TAG_SIZE.x + 0.02, TAG_SIZE.y + 0.015, 0.025)

	for i in LAYER_NAMES.size():
		var root := Node3D.new()
		root.name = "LayerTag_%02d_%s" % [i + 1, LAYER_NAMES[i]]
		tags_root.add_child(root)

		var border_mat := StandardMaterial3D.new()
		border_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		border_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		border_mat.cull_mode = BaseMaterial3D.CULL_BACK
		border_mat.render_priority = 2
		border_mat.albedo_color = COLOR_TAG_IDLE_BORDER

		var border := MeshInstance3D.new()
		border.mesh = border_quad
		border.material_override = border_mat
		border.position = Vector3(0.0, 0.0, -0.002)
		border.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(border)

		var bg_mat := StandardMaterial3D.new()
		bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bg_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
		bg_mat.cull_mode = BaseMaterial3D.CULL_BACK
		bg_mat.render_priority = 3
		bg_mat.albedo_color = COLOR_TAG_IDLE_BG

		var bg := MeshInstance3D.new()
		bg.mesh = quad
		bg.material_override = bg_mat
		bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(bg)

		var lbl := Label3D.new()
		lbl.text = LAYER_NAMES[i]
		if _ui_font != null:
			lbl.font = _ui_font
		lbl.font_size = 38
		lbl.pixel_size = 0.00095
		lbl.outline_size = 3
		lbl.outline_modulate = Color(0.01, 0.03, 0.08, 0.95)
		lbl.modulate = Color(0.95, 0.98, 1.0, 1.0)
		lbl.render_priority = 4
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.position = Vector3(0.0, 0.0, 0.004)
		root.add_child(lbl)

		var dot_mat := StandardMaterial3D.new()
		dot_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dot_mat.albedo_color = COLOR_TAG_IDLE_BORDER
		dot_mat.render_priority = 4
		var dot := MeshInstance3D.new()
		dot.mesh = dot_mesh
		dot.material_override = dot_mat
		dot.position = Vector3(TAG_SIZE.x * 0.5 + 0.008, 0.0, 0.004)
		dot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(dot)

		var area := Area3D.new()
		area.name = "TagHitArea"
		area.collision_layer = UI_LAYER_BIT
		area.collision_mask = 0
		area.monitoring = false
		area.monitorable = true
		area.set_meta("layer_index", i)
		area.input_event.connect(_on_area_input_event.bind(i))
		var cs := CollisionShape3D.new()
		cs.shape = hit_box
		area.add_child(cs)
		root.add_child(area)

		_tag_roots.append(root)
		_tag_bg_mats.append(bg_mat)
		_tag_border_mats.append(border_mat)
		_tag_labels.append(lbl)
		_tag_dot_mats.append(dot_mat)
		_tag_current_y.append(_layer_rest_y_center[i])


func _apply_explode_value(t: float) -> void:
	_explode_t = clampf(t, 0.0, 1.0)
	_apply_layer_transforms()
	if _forceps_layer_idx >= 0:
		_update_forceps_transform(0.0)
	_lines_dirty = true


func _apply_transforms_and_shaders() -> void:
	_apply_layer_transforms()
	_apply_material_states()
	_update_tag_styles()
	_update_forceps_transform(0.0)
	_lines_dirty = true


func _apply_layer_transforms() -> void:
	# Staged explode: outer layer (0 = Avabhasini) moves first, each next layer overlaps cleanly.
	var window: float = 0.46
	var step: float = (1.0 - window) / 5.0
	for i in LAYER_NAMES.size():
		var local_t: float = 0.0
		if i < 6:
			var start_t: float = float(i) * step
			local_t = clampf((_explode_t - start_t) / window, 0.0, 1.0)
			# Smooth ease-out cubic per stage
			local_t = 1.0 - pow(1.0 - local_t, 3.0)
		var off_y: float = EXPLODE_OFFSETS_Y[i] * local_t
		_layer_current_offset_y[i] = off_y

		var peel: float = _layer_peel_amount[i]
		var grp: Node3D = _layer_groups[i]
		grp.position = Vector3(0.0, off_y + peel * 0.022, 0.0)
		grp.rotation = Vector3(-deg_to_rad(2.8) * peel, 0.0, deg_to_rad(4.0) * peel)

	# Compute non-overlapping tag Y positions blended toward layer centers as block explodes.
	var raw_y: Array[float] = []
	for i in LAYER_NAMES.size():
		raw_y.append(_layer_rest_y_center[i] + _layer_current_offset_y[i])

	var spread_y: Array[float] = raw_y.duplicate()
	# Top-down pass then bottom-up pass to guarantee TAG_MIN_SPACING_Y without drifting off center.
	for i in range(1, LAYER_NAMES.size()):
		if spread_y[i] > spread_y[i - 1] - TAG_MIN_SPACING_Y:
			spread_y[i] = spread_y[i - 1] - TAG_MIN_SPACING_Y
	var min_allowed_bottom: float = 0.08
	if spread_y[LAYER_NAMES.size() - 1] < min_allowed_bottom:
		var shift: float = min_allowed_bottom - spread_y[LAYER_NAMES.size() - 1]
		for i in LAYER_NAMES.size():
			spread_y[i] += shift

	for i in LAYER_NAMES.size():
		_tag_current_y[i] = spread_y[i]
		_tag_roots[i].position = Vector3(TAG_X, spread_y[i], TAG_Z)


func _apply_material_states() -> void:
	var isolating: bool = (_focus_layer >= 0)
	for i in LAYER_NAMES.size():
		var is_focused: bool = (i == _focus_layer)
		var is_ghosted: bool = isolating and not is_focused
		var is_tamra_focus: bool = is_focused and (i == 3)
		var is_vedini_focus: bool = is_focused and (i == 4)
		var sum_glow: float = _layer_summary_glow[i]

		var entries: Array = _layer_surface_mats[i]
		for entry_var in entries:
			var entry: Dictionary = entry_var as Dictionary
			var mi: MeshInstance3D = entry["mesh"] as MeshInstance3D
			var s_idx: int = int(entry["surface_idx"])
			var is_nerve: bool = bool(entry["is_nerve"])

			var target_mat: ShaderMaterial = (entry["ghost_mat"] as ShaderMaterial) if is_ghosted else (entry["opaque_mat"] as ShaderMaterial)
			mi.set_surface_override_material(s_idx, target_mat)

			if is_ghosted:
				# Outer layers slightly more transparent so inner hero layer pops vividly.
				var alpha_val: float = 0.10 if i < _focus_layer else 0.15
				target_mat.set_shader_parameter("ghost_amount", 1.0)
				target_mat.set_shader_parameter("ghost_alpha", alpha_val)
				target_mat.set_shader_parameter("focus_strength", 0.0)
				target_mat.set_shader_parameter("rim_intensity", 0.0)
				target_mat.set_shader_parameter("pulse_strength", 0.0)
				target_mat.set_shader_parameter("summary_glow", 0.0)
			else:
				var is_summary_hero: bool = _summary_active and (i == _summary_active_idx)
				var focus_rim_col: Color = COLOR_VEDINI_PULSE if (is_vedini_focus or is_summary_hero) else (COLOR_TAMRA_COPPER if is_tamra_focus else (COLOR_SUMMARY_CYAN if sum_glow > 0.0 else COLOR_ACTIVE_EMERALD))
				var focus_rim_int: float = 1.25 if is_tamra_focus else (1.15 if is_summary_hero else (0.95 if is_focused else (0.34 if sum_glow > 0.0 else 0.06)))
				var face_glow_col: Color = COLOR_TAMRA_COPPER if is_tamra_focus else (COLOR_VEDINI_PULSE if is_summary_hero else COLOR_SUMMARY_CYAN)
				var face_glow_amt: float = 0.18 if is_tamra_focus else (0.45 if is_summary_hero else sum_glow)
				target_mat.set_shader_parameter("ghost_amount", 0.0)
				target_mat.set_shader_parameter("focus_strength", 1.0 if is_focused else 0.0)
				target_mat.set_shader_parameter("rim_color", focus_rim_col)
				target_mat.set_shader_parameter("rim_power", 2.8 if is_tamra_focus else 3.2)
				target_mat.set_shader_parameter("rim_intensity", focus_rim_int)
				target_mat.set_shader_parameter("pulse_color", COLOR_VEDINI_PULSE)
				target_mat.set_shader_parameter("pulse_strength", (1.45 if is_nerve else 0.65) if is_vedini_focus else 0.0)
				target_mat.set_shader_parameter("summary_color", face_glow_col)
				target_mat.set_shader_parameter("summary_glow", face_glow_amt)


func _update_tag_styles(summary_idx: int = -1) -> void:
	for i in LAYER_NAMES.size():
		var is_active: bool = (i == _focus_layer) or (i == summary_idx) or (_summary_highlight_all)
		var is_hover: bool = (i == _hovered_layer) and not is_active
		if is_active:
			var is_tamra: bool = (i == _focus_layer and i == 3)
			var is_sum_gold: bool = _summary_active and (i == summary_idx)
			_tag_bg_mats[i].albedo_color = COLOR_TAG_TAMRA_BG if is_tamra else (Color(0.32, 0.24, 0.05, 1.0) if is_sum_gold else COLOR_TAG_ACTIVE_BG)
			_tag_border_mats[i].albedo_color = COLOR_TAG_TAMRA_BORDER if is_tamra else (COLOR_VEDINI_PULSE if is_sum_gold else COLOR_TAG_ACTIVE_BORDER)
			_tag_dot_mats[i].albedo_color = COLOR_TAMRA_COPPER if is_tamra else (COLOR_VEDINI_PULSE if is_sum_gold else COLOR_ACTIVE_EMERALD)
			_tag_labels[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
			_tag_roots[i].scale = Vector3.ONE * 1.08
		elif is_hover:
			_tag_bg_mats[i].albedo_color = COLOR_TAG_HOVER_BG
			_tag_border_mats[i].albedo_color = COLOR_TAG_HOVER_BORDER
			_tag_dot_mats[i].albedo_color = COLOR_TAG_HOVER_BORDER
			_tag_labels[i].modulate = Color(0.98, 0.99, 1.0, 1.0)
			_tag_roots[i].scale = Vector3.ONE * 1.04
		else:
			_tag_bg_mats[i].albedo_color = COLOR_TAG_IDLE_BG
			_tag_border_mats[i].albedo_color = COLOR_TAG_IDLE_BORDER
			_tag_dot_mats[i].albedo_color = COLOR_TAG_IDLE_BORDER
			_tag_labels[i].modulate = Color(0.86, 0.92, 0.98, 1.0)
			_tag_roots[i].scale = Vector3.ONE


func _update_forceps_transform(extra_lift: float) -> void:
	if _forceps_layer_idx < 0 or _forceps_root == null or not forceps_pivot.visible:
		return

	var grp: Node3D = _layer_groups[_forceps_layer_idx]
	var local_corner := Vector3(_layer_slab_half_x * 0.92, _layer_rest_y_max[_forceps_layer_idx] - 0.008, _layer_slab_half_z * 0.80 * CORNER_Z_SIGN)
	var target_tip: Vector3 = grp.position + grp.basis * local_corner + Vector3(0.0, extra_lift, 0.0)
	var handle_dir: Vector3 = Vector3(0.88, 0.28, 0.42).normalized()
	var approach_offset: Vector3 = handle_dir * (1.0 - _forceps_slide_t) * 0.38

	forceps_pivot.position = target_tip + approach_offset
	# Basis.looking_at aligns local -Z (forceps handle) with handle_dir, tip stays pinned at origin.
	forceps_pivot.basis = Basis.looking_at(handle_dir, Vector3.UP)

	var pinch_gap: float = lerpf(0.0045, 0.0, _forceps_pinch_t)
	if _forceps_left_blade != null:
		_forceps_left_blade.position = _forceps_left_base_pos + Vector3(-pinch_gap, 0.0, 0.0)
	if _forceps_right_blade != null:
		_forceps_right_blade.position = _forceps_right_base_pos + Vector3(pinch_gap, 0.0, 0.0)


func _rebuild_dynamic_lines() -> void:
	# Single-draw-call ribbon quads for all 7 tag leader lines + slab side bracket ticks.
	var st_leaders := SurfaceTool.new()
	st_leaders.begin(Mesh.PRIMITIVE_TRIANGLES)

	for i in LAYER_NAMES.size():
		var is_active: bool = (i == _focus_layer) or (_layer_summary_glow[i] > 0.6)
		var active_col: Color = COLOR_VEDINI_PULSE if i == 4 else (COLOR_TAMRA_COPPER if i == 3 else COLOR_ACTIVE_EMERALD)
		var col: Color = active_col if is_active else Color(0.56, 0.78, 0.96, 1.0)
		var thickness: float = 0.0055 if is_active else 0.0034

		var tag_anchor := Vector3(TAG_X + TAG_SIZE.x * 0.5 + 0.016, _tag_current_y[i], TAG_Z)
		var slab_mid_y: float = _layer_rest_y_center[i] + _layer_groups[i].position.y
		var slab_x: float = -_layer_slab_half_x - 0.018
		var elbow := Vector3(slab_x - 0.08, _tag_current_y[i], TAG_Z)
		var target := Vector3(slab_x, slab_mid_y, TAG_Z)

		_add_ribbon_segment(st_leaders, tag_anchor, elbow, thickness, col)
		_add_ribbon_segment(st_leaders, elbow, target, thickness, col)

		# Tiny vertical height bracket hugging the left front edge of each slab.
		var half_h: float = maxf((_layer_rest_y_max[i] - _layer_rest_y_min[i]) * 0.44, 0.016)
		var b_top := Vector3(slab_x, slab_mid_y + half_h, TAG_Z)
		var b_bot := Vector3(slab_x, slab_mid_y - half_h, TAG_Z)
		_add_ribbon_segment(st_leaders, b_top, b_bot, thickness * 0.9, col)
		_add_ribbon_segment(st_leaders, b_top, b_top + Vector3(0.018, 0.0, 0.0), thickness * 0.85, col)
		_add_ribbon_segment(st_leaders, b_bot, b_bot + Vector3(0.018, 0.0, 0.0), thickness * 0.85, col)

	_leader_array_mesh.clear_surfaces()
	st_leaders.commit(_leader_array_mesh)

	# Single-draw-call glowing emerald corner framing brackets around the focused layer.
	_bracket_array_mesh.clear_surfaces()
	if _focus_layer >= 0 and _focus_layer < LAYER_NAMES.size():
		var st_b := SurfaceTool.new()
		st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
		var grp: Node3D = _layer_groups[_focus_layer]
		var y_min: float = _layer_rest_y_min[_focus_layer] - 0.006
		var y_max: float = _layer_rest_y_max[_focus_layer] + 0.006
		var hx: float = _layer_slab_half_x + 0.022
		var hz: float = _layer_slab_half_z + 0.022
		var seg_x: float = 0.085
		var seg_y: float = maxf((y_max - y_min) * 0.42, 0.026)
		var b_col: Color = COLOR_VEDINI_PULSE if _focus_layer == 4 else (COLOR_TAMRA_COPPER if _focus_layer == 3 else COLOR_ACTIVE_EMERALD)
		var bw: float = 0.0055

		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var corner_top: Vector3 = grp.position + grp.basis * Vector3(sx * hx, y_max, sz * hz)
				var corner_bot: Vector3 = grp.position + grp.basis * Vector3(sx * hx, y_min, sz * hz)
				var dir_x: Vector3 = grp.basis * Vector3(-sx * seg_x, 0.0, 0.0)
				var dir_z: Vector3 = grp.basis * Vector3(0.0, 0.0, -sz * seg_x)
				var dir_y_down: Vector3 = grp.basis * Vector3(0.0, -seg_y, 0.0)
				var dir_y_up: Vector3 = grp.basis * Vector3(0.0, seg_y, 0.0)

				_add_ribbon_segment(st_b, corner_top, corner_top + dir_x, bw, b_col)
				_add_ribbon_segment(st_b, corner_top, corner_top + dir_z, bw, b_col)
				_add_ribbon_segment(st_b, corner_top, corner_top + dir_y_down, bw, b_col)
				_add_ribbon_segment(st_b, corner_bot, corner_bot + dir_x, bw, b_col)
				_add_ribbon_segment(st_b, corner_bot, corner_bot + dir_z, bw, b_col)
				_add_ribbon_segment(st_b, corner_bot, corner_bot + dir_y_up, bw, b_col)

		st_b.commit(_bracket_array_mesh)


func _add_ribbon_segment(st: SurfaceTool, a: Vector3, b: Vector3, width: float, color: Color) -> void:
	var seg: Vector3 = b - a
	var seg_len: float = seg.length()
	if seg_len < 0.0005:
		return
	var dir: Vector3 = seg / seg_len
	var ref_up: Vector3 = Vector3(0.0, 0.0, 1.0)
	if absf(dir.dot(ref_up)) > 0.92:
		ref_up = Vector3(0.0, 1.0, 0.0)
	var side: Vector3 = dir.cross(ref_up).normalized() * (width * 0.5)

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


func _on_area_input_event(_camera: Node, event: InputEvent, _event_position: Vector3, _normal: Vector3, _shape_idx: int, layer_idx: int) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			pick_layer(layer_idx)
