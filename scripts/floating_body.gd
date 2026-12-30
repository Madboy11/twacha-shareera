class_name FloatingBody
extends Node3D

signal settled_near()
signal leaving_near()
signal narration_entered()
signal narration_exited()
signal energy_pulse_changed(amount: float)

enum State {
	FAR,
	TURN_TO_PLAYER,
	DESCEND,
	NEAR_STUDY,
	ASCEND,
}

@export_group("Proximity Thresholds")
@export var enter_radius: float = 2.55
@export var exit_radius: float = 3.35
@export var narration_enter_radius: float = 3.55
@export var narration_exit_radius: float = 4.35
@export var face_angle_threshold_deg: float = 5.0

@export_group("Heights & Scales")
@export var far_float_height: float = 0.68
@export var near_float_height: float = 0.14
@export var far_scale: float = 1.16
@export var near_scale: float = 1.00
@export var far_bob_amplitude: float = 0.052
@export var near_bob_amplitude: float = 0.022
@export var bob_speed: float = 1.08
@export var breathe_scale_amplitude: float = 0.006
@export var body_center_offset_y: float = 0.90

@export_group("Cinematic Timing & Feel")
@export var turn_min_duration: float = 0.28
@export var turn_max_duration: float = 0.62
@export var turn_anticipation_lift: float = 0.042
@export var max_turn_bank_deg: float = 2.4
@export var descend_duration: float = 0.56
@export var descend_anticipation_lift: float = 0.028
@export var descend_overshoot: float = 0.026
@export var ascend_delay: float = 0.16
@export var ascend_duration: float = 0.72
@export var follow_spring_omega: float = 6.8

@onready var model_pivot: Node3D = $ModelPivot

var _state: State = State.FAR
var _elapsed: float = 0.0
var _phase_elapsed: float = 0.0
var _phase_duration: float = 0.45
var _ascend_wait: float = 0.0

var _current_height: float = 0.68
var _current_scale: float = 1.16
var _current_yaw: float = 0.0
var _current_roll: float = 0.0
var _yaw_velocity: float = 0.0
var _start_height: float = 0.68
var _start_scale: float = 1.16
var _start_yaw: float = 0.0
var _target_yaw: float = 0.0
var _current_bob_amp: float = 0.052
var _current_y_offset: float = 0.0
var _energy_pulse: float = 0.0
var _player_head_xz: Vector2 = Vector2(0.0, 3.65)
var _emitted_near: bool = false
var _narration_near: bool = true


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


func is_narration_near() -> bool:
	return _narration_near


func set_narration_near(near_state: bool) -> void:
	_narration_near = near_state


func get_facing_yaw() -> float:
	return _current_yaw


func get_current_height() -> float:
	return _current_height


func get_current_scale() -> float:
	return _current_scale


func get_energy_pulse() -> float:
	return _energy_pulse


func get_visual_center() -> Vector3:
	return global_position + Vector3(0.0, _current_height + body_center_offset_y * _current_scale, 0.0)


func get_head_top_y() -> float:
	return global_position.y + _current_height + 1.82 * _current_scale


func set_facing_yaw_immediate(yaw_rad: float) -> void:
	_current_yaw = wrapf(yaw_rad, -PI, PI)
	_yaw_velocity = 0.0
	_current_roll = 0.0
	_apply_transform()


func _process(delta: float) -> void:
	if model_pivot == null:
		return

	var dt: float = minf(delta, 0.05)
	_elapsed += dt
	var body_xz := Vector2(global_position.x, global_position.z)
	var to_player: Vector2 = _player_head_xz - body_xz
	var dist: float = to_player.length()
	var desired_yaw: float = atan2(to_player.x, to_player.y) if dist > 0.001 else _current_yaw

	if _narration_near and dist > narration_exit_radius:
		_narration_near = false
		narration_exited.emit()
	elif not _narration_near and dist <= narration_enter_radius:
		_narration_near = true
		narration_entered.emit()

	var target_pulse: float = 0.0
	var target_roll: float = 0.0
	_current_y_offset = lerpf(_current_y_offset, 0.0, 1.0 - exp(-10.0 * dt))

	match _state:
		State.FAR:
			_current_height = lerpf(_current_height, far_float_height, 1.0 - exp(-8.0 * dt))
			_current_scale = lerpf(_current_scale, far_scale, 1.0 - exp(-8.0 * dt))
			_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude, 1.0 - exp(-4.0 * dt))
			_yaw_velocity = lerpf(_yaw_velocity, 0.0, 1.0 - exp(-8.0 * dt))
			if dist <= enter_radius:
				_begin_approach(desired_yaw)

		State.TURN_TO_PLAYER:
			if dist > exit_radius:
				_begin_ascend()
			else:
				_phase_elapsed += dt
				var u: float = clampf(_phase_elapsed / maxf(_phase_duration, 0.001), 0.0, 1.0)
				var e: float = _smootherstep(u)
				_target_yaw = desired_yaw
				var total_diff: float = wrapf(_target_yaw - _start_yaw, -PI, PI)
				var prev_yaw: float = _current_yaw
				_current_yaw = wrapf(_start_yaw + total_diff * e, -PI, PI)
				_yaw_velocity = wrapf(_current_yaw - prev_yaw, -PI, PI) / maxf(dt, 0.0001)
				# Graceful mid-turn lift & delicate bank into the turn.
				_current_y_offset = sin(u * PI) * turn_anticipation_lift
				target_roll = clampf(-_yaw_velocity * 0.012, -deg_to_rad(max_turn_bank_deg), deg_to_rad(max_turn_bank_deg))
				target_pulse = 0.45 * sin(u * PI)
				_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude * 0.35, 1.0 - exp(-8.0 * dt))
				if u >= 1.0:
					_current_yaw = _target_yaw
					_yaw_velocity = 0.0
					_begin_descend()

		State.DESCEND:
			if dist > exit_radius:
				_begin_ascend()
			else:
				_phase_elapsed += dt
				var u: float = clampf(_phase_elapsed / maxf(descend_duration, 0.001), 0.0, 1.0)
				var curve_h: float = _eval_descend_curve(u)
				var curve_s: float = _eval_descend_scale_curve(u)
				_current_height = _start_height + (near_float_height - _start_height) * curve_h
				_current_scale = _start_scale + (near_scale - _start_scale) * curve_s
				_current_y_offset = 0.0
				_current_bob_amp = lerpf(_current_bob_amp, near_bob_amplitude, 1.0 - exp(-9.0 * dt))
				_step_yaw_spring(desired_yaw, follow_spring_omega * 0.85, dt)
				target_roll = clampf(-_yaw_velocity * 0.008, -deg_to_rad(max_turn_bank_deg * 0.6), deg_to_rad(max_turn_bank_deg * 0.6))
				# Chamber rings flare brightly during the drop and settle gently.
				target_pulse = 0.95 * sin(clampf(u, 0.0, 1.0) * PI)
				if u >= 1.0:
					_current_height = near_float_height
					_current_scale = near_scale
					_state = State.NEAR_STUDY
					_energy_pulse = maxf(_energy_pulse, 0.85)
					if not _emitted_near:
						_emitted_near = true
						settled_near.emit()

		State.NEAR_STUDY:
			_current_height = lerpf(_current_height, near_float_height, 1.0 - exp(-12.0 * dt))
			_current_scale = lerpf(_current_scale, near_scale, 1.0 - exp(-12.0 * dt))
			_current_bob_amp = lerpf(_current_bob_amp, near_bob_amplitude, 1.0 - exp(-6.0 * dt))
			_step_yaw_spring(desired_yaw, follow_spring_omega, dt)
			target_roll = clampf(-_yaw_velocity * 0.008, -deg_to_rad(max_turn_bank_deg * 0.5), deg_to_rad(max_turn_bank_deg * 0.5))
			target_pulse = 0.25
			if dist > exit_radius:
				_begin_ascend()

		State.ASCEND:
			if dist <= enter_radius:
				_begin_approach(desired_yaw)
			else:
				_current_bob_amp = lerpf(_current_bob_amp, far_bob_amplitude, 1.0 - exp(-4.0 * dt))
				_yaw_velocity = lerpf(_yaw_velocity, 0.0, 1.0 - exp(-7.0 * dt))
				if _ascend_wait > 0.0:
					_ascend_wait = maxf(0.0, _ascend_wait - dt)
					target_pulse = 0.15
				else:
					_phase_elapsed += dt
					var u: float = clampf(_phase_elapsed / maxf(ascend_duration, 0.001), 0.0, 1.0)
					var e: float = _smootherstep(u)
					_current_height = lerpf(_start_height, far_float_height, e)
					_current_scale = lerpf(_start_scale, far_scale, e)
					target_pulse = 0.35 * sin(u * PI)
					if u >= 1.0:
						_current_height = far_float_height
						_current_scale = far_scale
						_state = State.FAR

	_current_roll = lerpf(_current_roll, target_roll, 1.0 - exp(-10.0 * dt))
	_energy_pulse = lerpf(_energy_pulse, target_pulse, 1.0 - exp(-7.0 * dt))
	energy_pulse_changed.emit(_energy_pulse)
	_apply_transform()


func _eval_descend_curve(u: float) -> float:
	# 3-part cinematic curve: micro-anticipation lift -> brisk drop -> soft overshoot settle.
	if u < 0.14:
		var a: float = u / 0.14
		var s: float = sin(a * PI)
		return -s * (descend_anticipation_lift / maxf(_start_height - near_float_height, 0.1))
	elif u < 0.78:
		var d: float = (u - 0.14) / 0.64
		var eased: float = 1.0 - pow(1.0 - d, 3.2)
		var peak: float = 1.0 + (descend_overshoot / maxf(_start_height - near_float_height, 0.1))
		return lerpf(0.0, peak, eased)
	else:
		var c: float = (u - 0.78) / 0.22
		var peak: float = 1.0 + (descend_overshoot / maxf(_start_height - near_float_height, 0.1))
		return lerpf(peak, 1.0, _smootherstep(c))


func _eval_descend_scale_curve(u: float) -> float:
	if u < 0.14:
		return 0.0
	var d: float = clampf((u - 0.14) / 0.86, 0.0, 1.0)
	return 1.0 - pow(1.0 - d, 3.6)


func _step_yaw_spring(desired_yaw: float, omega: float, dt: float) -> void:
	# Critically damped angular spring: zero overshoot, silky tracking around 360 deg.
	var diff: float = wrapf(desired_yaw - _current_yaw, -PI, PI)
	var exp_term: float = exp(-omega * dt)
	var temp: float = (_yaw_velocity - omega * diff) * dt
	_yaw_velocity = (_yaw_velocity - omega * temp) * exp_term
	var next_diff: float = (diff - temp) * exp_term
	_current_yaw = wrapf(desired_yaw - next_diff, -PI, PI)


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
	_ascend_wait = ascend_delay if _current_height < far_float_height - 0.05 else 0.0


func _smootherstep(u: float) -> float:
	var c: float = clampf(u, 0.0, 1.0)
	return c * c * c * (c * (c * 6.0 - 15.0) + 10.0)


func _apply_transform() -> void:
	var bob: float = sin(_elapsed * bob_speed) * _current_bob_amp + sin(_elapsed * bob_speed * 0.43 + 1.2) * (_current_bob_amp * 0.32)
	var breathe: float = 1.0 + sin(_elapsed * bob_speed * 0.95) * breathe_scale_amplitude
	model_pivot.rotation = Vector3(0.0, _current_yaw, _current_roll)
	model_pivot.scale = Vector3(_current_scale, _current_scale * breathe, _current_scale)
	model_pivot.position.y = _current_height + _current_y_offset + bob


const SKIN_DETAIL_NORMAL_PATH: String = "res://assests/textures/lab_pbr/skin_detail_normal.png"
const SKIN_DETAIL_ROUGH_PATH: String = "res://assests/textures/lab_pbr/skin_detail_rough.png"

func _tune_imported_materials(root: Node) -> void:
	var skin_norm: Texture2D = load(SKIN_DETAIL_NORMAL_PATH) as Texture2D if ResourceLoader.exists(SKIN_DETAIL_NORMAL_PATH) else null
	var skin_rough: Texture2D = load(SKIN_DETAIL_ROUGH_PATH) as Texture2D if ResourceLoader.exists(SKIN_DETAIL_ROUGH_PATH) else null
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null and mi.mesh.get_surface_count() > 0:
				var src_mat := mi.mesh.surface_get_material(0) as StandardMaterial3D
				if src_mat != null:
					var mat := src_mat.duplicate() as StandardMaterial3D
					mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					if mi.name == "Object_143":
						mat.albedo_color = Color(0.66, 0.52, 0.40, 1.0)
						mat.metallic = 0.0
						mat.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
						mat.rim_enabled = false
						if skin_norm != null:
							mat.normal_enabled = true
							mat.normal_texture = skin_norm
							mat.normal_scale = 0.62
						if skin_rough != null:
							mat.roughness_texture = skin_rough
							mat.roughness = 0.96
						else:
							mat.roughness = 0.64
						mat.uv1_scale = Vector3(16.0, 16.0, 16.0)
					elif mi.name == "Object_145":
						mat.albedo_color = Color(0.76, 0.78, 0.80, 1.0)
						mat.roughness = 0.28
						mat.metallic = 0.0
					elif mi.name == "Object_146":
						mat.albedo_color = Color(0.09, 0.16, 0.36, 1.0)
						mat.roughness = 0.22
						mat.metallic = 0.0
					mi.set_surface_override_material(0, mat)
		for child in cur.get_children():
			stack.append(child)
