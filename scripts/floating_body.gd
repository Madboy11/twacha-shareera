class_name FloatingBody
extends Node3D

signal settled_near()
signal leaving_near()

enum State {
	FAR,
	TURN_TO_PLAYER,
	DESCEND,
	NEAR_STUDY,
	ASCEND,
}

@export_group("Proximity Thresholds")
@export var enter_radius: float = 2.45
@export var exit_radius: float = 3.25
@export var face_angle_threshold_deg: float = 6.0

@export_group("Heights & Scales")
@export var far_float_height: float = 0.68
@export var near_float_height: float = 0.14
@export var far_scale: float = 1.18
@export var near_scale: float = 1.00
@export var far_bob_amplitude: float = 0.055
@export var near_bob_amplitude: float = 0.025
@export var bob_speed: float = 1.15
@export var body_center_offset_y: float = 0.90

@export_group("Cinematic Timing")
@export var turn_min_duration: float = 0.24
@export var turn_max_duration: float = 0.56
@export var descend_duration: float = 0.40
@export var ascend_delay: float = 0.14
@export var ascend_duration: float = 0.65
@export var follow_turn_speed: float = 7.5
@export var descend_turn_speed: float = 6.0

@onready var model_pivot: Node3D = $ModelPivot

var _state: State = State.FAR
var _elapsed: float = 0.0
var _phase_elapsed: float = 0.0
var _phase_duration: float = 0.40
var _ascend_wait: float = 0.0

var _current_height: float = 0.68
var _current_scale: float = 1.18
var _current_yaw: float = 0.0
var _start_height: float = 0.68
var _start_scale: float = 1.18
var _start_yaw: float = 0.0
var _target_yaw: float = 0.0
var _current_bob_amp: float = 0.055
var _player_head_xz: Vector2 = Vector2(0.0, 3.20)
var _emitted_near: bool = false


func _ready() -> void:
	_current_height = far_float_height
	_current_scale = far_scale
	_current_bob_amp = far_bob_amplitude
	if model_pivot != null:
		_current_yaw = model_pivot.rotation.y
		_tune_imported_materials(model_pivot)
		_apply_transform()


func set_player_head_position(head_pos: Vector3) -> void:
	_player_head_xz = Vector2(head_pos.x, head_pos.z)


func get_state() -> State:
	return _state


func is_near_settled() -> bool:
	return _state == State.NEAR_STUDY


func get_facing_yaw() -> float:
	return _current_yaw


func get_current_height() -> float:
	return _current_height


func get_current_scale() -> float:
	return _current_scale


func get_visual_center() -> Vector3:
	return global_position + Vector3(0.0, _current_height + body_center_offset_y * _current_scale, 0.0)


func get_head_top_y() -> float:
	return global_position.y + _current_height + 1.82 * _current_scale


func set_facing_yaw_immediate(yaw_rad: float) -> void:
	_current_yaw = wrapf(yaw_rad, -PI, PI)
	_apply_transform()


func _process(delta: float) -> void:
	if model_pivot == null:
		return

	_elapsed += delta
	var body_xz := Vector2(global_position.x, global_position.z)
	var to_player: Vector2 = _player_head_xz - body_xz
	var dist: float = to_player.length()
	var desired_yaw: float = atan2(to_player.x, to_player.y) if dist > 0.001 else _current_yaw

	match _state:
		State.FAR:
			_current_height = far_float_height
			_current_scale = far_scale
			_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude, 1.0 - exp(-4.0 * delta))
			if dist <= enter_radius:
				_begin_approach(desired_yaw)

		State.TURN_TO_PLAYER:
			if dist > exit_radius:
				_begin_ascend()
			else:
				_phase_elapsed += delta
				var u: float = clampf(_phase_elapsed / maxf(_phase_duration, 0.001), 0.0, 1.0)
				var e: float = _smootherstep(u)
				_target_yaw = desired_yaw
				var total_diff: float = wrapf(_target_yaw - _start_yaw, -PI, PI)
				_current_yaw = wrapf(_start_yaw + total_diff * e, -PI, PI)
				_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude * 0.45, 1.0 - exp(-8.0 * delta))
				if u >= 1.0:
					_current_yaw = _target_yaw
					_begin_descend()

		State.DESCEND:
			if dist > exit_radius:
				_begin_ascend()
			else:
				_phase_elapsed += delta
				var u: float = clampf(_phase_elapsed / maxf(descend_duration, 0.001), 0.0, 1.0)
				# Ease-out quart: brisk confident drop that cushions smoothly into place.
				var e: float = 1.0 - pow(1.0 - u, 4.0)
				_current_height = lerpf(_start_height, near_float_height, e)
				_current_scale = lerpf(_start_scale, near_scale, e)
				_current_bob_amp = lerpf(_current_bob_amp, near_bob_amplitude, 1.0 - exp(-10.0 * delta))
				_current_yaw = wrapf(lerp_angle(_current_yaw, desired_yaw, 1.0 - exp(-descend_turn_speed * delta)), -PI, PI)
				if u >= 1.0:
					_current_height = near_float_height
					_current_scale = near_scale
					_state = State.NEAR_STUDY
					if not _emitted_near:
						_emitted_near = true
						settled_near.emit()

		State.NEAR_STUDY:
			_current_height = near_float_height
			_current_scale = near_scale
			_current_bob_amp = lerpf(_current_bob_amp, near_bob_amplitude, 1.0 - exp(-6.0 * delta))
			_current_yaw = wrapf(lerp_angle(_current_yaw, desired_yaw, 1.0 - exp(-follow_turn_speed * delta)), -PI, PI)
			if dist > exit_radius:
				_begin_ascend()

		State.ASCEND:
			if dist <= enter_radius:
				_begin_approach(desired_yaw)
			else:
				_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude, 1.0 - exp(-4.0 * delta))
				if _ascend_wait > 0.0:
					_ascend_wait = maxf(0.0, _ascend_wait - delta)
				else:
					_phase_elapsed += delta
					var u: float = clampf(_phase_elapsed / maxf(ascend_duration, 0.001), 0.0, 1.0)
					var e: float = _smootherstep(u)
					_current_height = lerpf(_start_height, far_float_height, e)
					_current_scale = lerpf(_start_scale, far_scale, e)
					if u >= 1.0:
						_current_height = far_float_height
						_current_scale = far_scale
						_state = State.FAR

	_apply_transform()


func _begin_approach(desired_yaw: float) -> void:
	var angle_diff: float = absf(wrapf(desired_yaw - _current_yaw, -PI, PI))
	if angle_diff > deg_to_rad(face_angle_threshold_deg):
		_state = State.TURN_TO_PLAYER
		_start_yaw = _current_yaw
		_target_yaw = desired_yaw
		_phase_elapsed = 0.0
		_phase_duration = lerpf(turn_min_duration, turn_max_duration, clampf(angle_diff / PI, 0.0, 1.0))
	else:
		_begin_descend()


func _begin_descend() -> void:
	_state = State.DESCEND
	_start_height = _current_height
	_start_scale = _current_scale
	_phase_elapsed = 0.0
	_emitted_near = false


func _begin_ascend() -> void:
	if _emitted_near or _state == State.NEAR_STUDY:
		_emitted_near = false
		leaving_near.emit()
	_state = State.ASCEND
	_start_height = _current_height
	_start_scale = _current_scale
	_phase_elapsed = 0.0
	_ascend_wait = ascend_delay if _state == State.ASCEND and _current_height < far_float_height - 0.05 else 0.0


func _smootherstep(u: float) -> float:
	var c: float = clampf(u, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


func _apply_transform() -> void:
	model_pivot.rotation = Vector3(0.0, _current_yaw, 0.0)
	model_pivot.scale = Vector3.ONE * _current_scale
	model_pivot.position.y = _current_height + sin(_elapsed * bob_speed) * _current_bob_amp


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
