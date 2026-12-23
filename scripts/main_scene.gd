class_name MainScene
extends Node3D

@export var visible_mesh_radius: float = 10.0
@export_range(0.1, 0.95, 0.001) var walk_radius_ratio: float = 0.70710678
@export_range(0.1, 0.95, 0.01) var fade_start_ratio: float = 0.72
@export var min_body_distance: float = 0.75

@onready var floor_mesh: MeshInstance3D = $Floor/BlueMeshFloor
@onready var floor_collision: CollisionShape3D = $Floor/FloorBody/CollisionShape3D
@onready var floating_body: FloatingBody = $FloatingBody
@onready var body_labels: BodyLabels = $BodyLabels
@onready var vr_rig: VRRig = $VRRig
@onready var lighting_root: Node3D = $Lighting
@onready var body_key_light: SpotLight3D = $Lighting/BodyKeyLight
@onready var body_fill_light: SpotLight3D = $Lighting/BodyFillLight
@onready var body_rim_light: SpotLight3D = $Lighting/BodyRimLight
@onready var hint_label: Label = $HUD/HintLabel
@onready var desktop_info_card: PanelContainer = $HUD/InfoCard
@onready var desktop_status_label: Label = $HUD/InfoCard/Margin/VBox/StatusLabel
@onready var desktop_title_label: Label = $HUD/InfoCard/Margin/VBox/TitleLabel
@onready var desktop_subtitle_label: Label = $HUD/InfoCard/Margin/VBox/SubtitleLabel
@onready var desktop_summary_label: Label = $HUD/InfoCard/Margin/VBox/SummaryLabel

var _floor_material: ShaderMaterial = null
var _zone_center := Vector2.ZERO
var _current_scene_index: int = 0


func get_walk_radius() -> float:
	return visible_mesh_radius * walk_radius_ratio


func _ready() -> void:
	_zone_center = Vector2(floating_body.global_position.x, floating_body.global_position.z)
	_configure_floor()
	_configure_rig()
	_configure_labels()
	_update_dynamic_tracking()
	_apply_scene_info(_current_scene_index, false)
	_on_vr_mode_changed(vr_rig.is_vr_active)


func _process(_delta: float) -> void:
	_update_dynamic_tracking()
	if hint_label != null and not vr_rig.is_vr_active:
		hint_label.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED


func _update_dynamic_tracking() -> void:
	if vr_rig == null:
		return
	var head_pos: Vector3 = vr_rig.get_head_position()
	if _floor_material != null:
		_floor_material.set_shader_parameter("player_pos", head_pos)
	if floating_body != null:
		floating_body.set_player_head_position(head_pos)
		if lighting_root != null:
			lighting_root.rotation = Vector3(0.0, floating_body.get_facing_yaw(), 0.0)
		_aim_body_lights()
		if body_labels != null:
			body_labels.set_tracking_context(
				head_pos,
				floating_body.get_head_top_y(),
				floating_body.get_current_scale(),
				floating_body.get_facing_yaw()
			)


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
	vr_rig.label_hover_changed.connect(_on_rig_label_hover_changed)
	vr_rig.label_selected.connect(_on_rig_label_selected)
	vr_rig.info_panel_toggled.connect(_on_info_panel_toggled)


func _configure_labels() -> void:
	if body_labels == null:
		return
	body_labels.set_selected_index(_current_scene_index)
	body_labels.chapter_selected.connect(_on_chapter_selected)
	if floating_body != null:
		floating_body.settled_near.connect(func() -> void:
			body_labels.set_revealed(true)
		)
		floating_body.leaving_near.connect(func() -> void:
			body_labels.set_revealed(false)
		)


func _on_rig_label_hover_changed(index: int) -> void:
	if body_labels != null:
		body_labels.set_hovered_index(index)


func _on_rig_label_selected(index: int) -> void:
	if body_labels != null:
		body_labels.select_chapter(index)


func _on_chapter_selected(index: int) -> void:
	_current_scene_index = index
	_apply_scene_info(index, true)


func _apply_scene_info(index: int, allow_scene_switch: bool) -> void:
	var entry: Dictionary = SceneCatalog.get_scene(index)
	if entry.is_empty():
		return
	var target_path: String = str(entry.get("scene_path", ""))
	var is_available: bool = SceneCatalog.is_available(entry)
	var current_path: String = scene_file_path
	var is_active_scene: bool = is_available and (target_path == current_path or index == 0)

	if vr_rig != null:
		vr_rig.set_scene_info(entry, is_active_scene)

	if desktop_status_label != null:
		desktop_status_label.text = "ACTIVE SCENE" if is_active_scene else "COMING SOON • PREVIEW"
		desktop_status_label.modulate = Color(0.32, 0.90, 1.0, 1.0) if is_active_scene else Color(1.0, 0.80, 0.34, 1.0)
	if desktop_title_label != null:
		desktop_title_label.text = "%02d · %s" % [int(entry.get("number", index + 1)), str(entry.get("title", ""))]
	if desktop_subtitle_label != null:
		desktop_subtitle_label.text = str(entry.get("subtitle", ""))
	if desktop_summary_label != null:
		desktop_summary_label.text = str(entry.get("summary", ""))

	if allow_scene_switch and is_available and target_path != current_path:
		get_tree().change_scene_to_file(target_path)


func _on_vr_mode_changed(is_active: bool) -> void:
	if hint_label != null:
		hint_label.visible = not is_active and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if desktop_info_card != null:
		desktop_info_card.visible = (not is_active) and vr_rig.is_info_panel_open()


func _on_info_panel_toggled(is_open: bool) -> void:
	if desktop_info_card != null and not vr_rig.is_vr_active:
		desktop_info_card.visible = is_open


func _aim_body_lights() -> void:
	var target: Vector3 = floating_body.get_visual_center()
	body_key_light.look_at(target, Vector3.UP)
	body_fill_light.look_at(target + Vector3(0.0, -0.05, 0.0), Vector3.UP)
	body_rim_light.look_at(target + Vector3(0.0, 0.1, 0.0), Vector3.UP)
