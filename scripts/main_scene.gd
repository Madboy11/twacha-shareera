class_name MainScene
extends Node3D

@export var visible_mesh_radius: float = 10.0
@export_range(0.1, 0.95, 0.001) var walk_radius_ratio: float = 0.70710678
@export_range(0.1, 0.95, 0.01) var fade_start_ratio: float = 0.72
@export var min_body_distance: float = 0.75

@onready var floor_mesh: MeshInstance3D = $Floor/BlueMeshFloor
@onready var floor_collision: CollisionShape3D = $Floor/FloorBody/CollisionShape3D
@onready var floating_body: FloatingBody = $FloatingBody
@onready var vr_rig: VRRig = $VRRig
@onready var body_key_light: SpotLight3D = $Lighting/BodyKeyLight
@onready var body_fill_light: SpotLight3D = $Lighting/BodyFillLight
@onready var body_rim_light: SpotLight3D = $Lighting/BodyRimLight
@onready var hint_label: Label = $HUD/HintLabel

var _floor_material: ShaderMaterial = null
var _zone_center := Vector2.ZERO


func get_walk_radius() -> float:
	return visible_mesh_radius * walk_radius_ratio


func _ready() -> void:
	_zone_center = Vector2(floating_body.global_position.x, floating_body.global_position.z)
	_configure_floor()
	_configure_rig()
	_aim_body_lights()
	_on_vr_mode_changed(vr_rig.is_vr_active)


func _process(_delta: float) -> void:
	if _floor_material != null and vr_rig != null:
		_floor_material.set_shader_parameter("player_pos", vr_rig.get_head_position())
	if hint_label != null and not vr_rig.is_vr_active:
		hint_label.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _configure_floor() -> void:
	var side: float = maxf(visible_mesh_radius * 2.4, 4.0)
	var plane := floor_mesh.mesh as PlaneMesh
	if plane != null:
		plane.size = Vector2(side, side)
	floor_mesh.global_position = Vector3(_zone_center.x, 0.0, _zone_center.y)

	if floor_collision != null:
		var box := floor_collision.shape as BoxShape3D
		if box != null:
			box.size = Vector3(side, box.size.y, side)
		floor_collision.global_position = Vector3(_zone_center.x, -0.1, _zone_center.y)

	_floor_material = floor_mesh.material_override as ShaderMaterial
	if _floor_material == null and floor_mesh.mesh != null and floor_mesh.mesh.get_surface_count() > 0:
		_floor_material = floor_mesh.get_active_material(0) as ShaderMaterial

	if _floor_material != null:
		_floor_material.set_shader_parameter("zone_center", _zone_center)
		_floor_material.set_shader_parameter("visible_radius", visible_mesh_radius)
		_floor_material.set_shader_parameter("fade_start_ratio", fade_start_ratio)
		_floor_material.set_shader_parameter("walk_radius", get_walk_radius())
		_floor_material.set_shader_parameter("player_pos", vr_rig.get_head_position())


func _configure_rig() -> void:
	vr_rig.configure_bounds(_zone_center, get_walk_radius(), min_body_distance)
	vr_rig.vr_mode_changed.connect(_on_vr_mode_changed)
	vr_rig.body_rotate_delta.connect(floating_body.apply_manual_rotation)
	vr_rig.toggle_auto_rotate_requested.connect(floating_body.toggle_auto_rotate)
	vr_rig.reset_body_requested.connect(floating_body.reset_pose)


func _on_vr_mode_changed(is_active: bool) -> void:
	if hint_label != null:
		hint_label.visible = not is_active and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _aim_body_lights() -> void:
	var target: Vector3 = floating_body.get_visual_center()
	body_key_light.look_at(target, Vector3.UP)
	body_fill_light.look_at(target + Vector3(0.0, -0.05, 0.0), Vector3.UP)
	body_rim_light.look_at(target + Vector3(0.0, 0.1, 0.0), Vector3.UP)
