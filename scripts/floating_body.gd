class_name FloatingBody
extends Node3D

@export_group("Vertical Float")
@export var far_float_height: float = 0.65
@export var near_float_height: float = 0.14
@export var bob_amplitude: float = 0.055
@export var bob_speed: float = 1.15

@export_group("Proximity Scale & Height")
@export var near_distance: float = 2.0
@export var far_distance: float = 4.4
@export var far_scale: float = 1.18
@export var near_scale: float = 1.00
@export var response_speed: float = 4.2
@export var body_center_offset_y: float = 0.90

@onready var model_pivot: Node3D = $ModelPivot

var _elapsed: float = 0.0
var _proximity_t: float = 0.25
var _current_height: float = 0.35
var _current_scale: float = 1.04
var _player_head_xz: Vector2 = Vector2(0.0, 2.65)
var _initialized_pose: bool = false


func _ready() -> void:
	if model_pivot != null:
		model_pivot.rotation = Vector3.ZERO
		_tune_imported_materials(model_pivot)
		_apply_proximity_immediate(_compute_target_proximity_t())


func set_player_head_position(head_pos: Vector3) -> void:
	_player_head_xz = Vector2(head_pos.x, head_pos.z)
	if not _initialized_pose and model_pivot != null:
		_apply_proximity_immediate(_compute_target_proximity_t())


func _compute_target_proximity_t() -> float:
	var body_xz := Vector2(global_position.x, global_position.z)
	var dist: float = _player_head_xz.distance_to(body_xz)
	var span: float = maxf(far_distance - near_distance, 0.01)
	var linear_t: float = clampf((dist - near_distance) / span, 0.0, 1.0)
	return smoothstep(0.0, 1.0, linear_t)


func _apply_proximity_immediate(target_t: float) -> void:
	_proximity_t = target_t
	_current_height = lerpf(near_float_height, far_float_height, _proximity_t)
	_current_scale = lerpf(near_scale, far_scale, _proximity_t)
	_initialized_pose = true
	if model_pivot != null:
		model_pivot.rotation = Vector3.ZERO
		model_pivot.scale = Vector3.ONE * _current_scale
		model_pivot.position.y = _current_height


func _process(delta: float) -> void:
	if model_pivot == null:
		return

	_elapsed += delta
	var target_t: float = _compute_target_proximity_t()
	var alpha: float = 1.0 - exp(-response_speed * delta)
	_proximity_t = lerpf(_proximity_t, target_t, alpha)
	_current_height = lerpf(near_float_height, far_float_height, _proximity_t)
	_current_scale = lerpf(near_scale, far_scale, _proximity_t)

	# Vertical-only floating; rotation is intentionally locked facing +Z.
	model_pivot.rotation = Vector3.ZERO
	model_pivot.scale = Vector3.ONE * _current_scale
	model_pivot.position.y = _current_height + sin(_elapsed * bob_speed) * bob_amplitude


func get_proximity_t() -> float:
	return _proximity_t


func get_current_height() -> float:
	return _current_height


func get_current_scale() -> float:
	return _current_scale


func get_visual_center() -> Vector3:
	return global_position + Vector3(0.0, _current_height + body_center_offset_y * _current_scale, 0.0)


func get_head_top_y() -> float:
	return global_position.y + _current_height + 1.82 * _current_scale


func _tune_imported_materials(root: Node) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var src_mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
				if src_mat != null:
					var mat := src_mat.duplicate() as StandardMaterial3D
					if mi.name == "Object_143":
						mat.roughness = 0.68
					elif mi.name == "Object_145":
						mat.albedo_color = Color(0.72, 0.72, 0.72, 1.0)
						mat.roughness = 0.32
					elif mi.name == "Object_146":
						mat.albedo_color = Color(0.08, 0.14, 0.38, 1.0)
						mat.roughness = 0.25
					mi.set_surface_override_material(0, mat)
		for child in cur.get_children():
			stack.append(child)
