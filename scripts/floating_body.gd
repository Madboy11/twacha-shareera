class_name FloatingBody
extends Node3D

@export var float_height: float = 0.35
@export var bob_amplitude: float = 0.06
@export var bob_speed: float = 1.15
@export var rotate_speed_deg: float = 6.0
@export var body_center_offset_y: float = 0.90

@onready var model_pivot: Node3D = $ModelPivot

var _elapsed: float = 0.0
var _auto_rotate_enabled: bool = true


func _ready() -> void:
	if model_pivot != null:
		model_pivot.position.y = float_height
		_tune_imported_materials(model_pivot)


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


func _process(delta: float) -> void:
	_elapsed += delta
	model_pivot.position.y = float_height + sin(_elapsed * bob_speed) * bob_amplitude
	if _auto_rotate_enabled and not is_zero_approx(rotate_speed_deg):
		model_pivot.rotate_y(deg_to_rad(rotate_speed_deg) * delta)


func apply_manual_rotation(delta_rad: float) -> void:
	if model_pivot != null:
		model_pivot.rotate_y(delta_rad)


func toggle_auto_rotate() -> bool:
	_auto_rotate_enabled = not _auto_rotate_enabled
	return _auto_rotate_enabled


func reset_pose() -> void:
	_auto_rotate_enabled = true
	if model_pivot != null:
		model_pivot.rotation = Vector3.ZERO
		model_pivot.position.y = float_height


func get_visual_center() -> Vector3:
	return global_position + Vector3(0.0, float_height + body_center_offset_y, 0.0)
