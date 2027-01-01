class_name VRHandVisual
extends Node3D

## Controls a sculpted left or right VR hand GLB (vr_hand_left.glb / vr_hand_right.glb)
## with smooth exponential-lerp finger curls driven by OpenXR analog trigger & grip values.

@export var is_left: bool = false
@export var curl_lerp_speed: float = 18.0
@export var accent_lerp_speed: float = 12.0

@export_group("Rest & Max Flexion")
@export_range(0.0, 0.4, 0.01) var relaxed_index_curl: float = 0.12
@export_range(0.0, 0.4, 0.01) var relaxed_grip_curl: float = 0.20
@export_range(0.0, 0.4, 0.01) var relaxed_thumb_curl: float = 0.14
@export var base_accent_energy: float = 3.2

const FINGER_JOINT_NAMES: Array[String] = [
	"Thumb_CMC", "Thumb_MCP", "Thumb_IP",
	"Index_MCP", "Index_PIP", "Index_DIP",
	"Middle_MCP", "Middle_PIP", "Middle_DIP",
	"Ring_MCP", "Ring_PIP", "Ring_DIP",
	"Pinky_MCP", "Pinky_PIP", "Pinky_DIP",
]

const MAX_MCP_RAD: float = deg_to_rad(74.0)
const MAX_PIP_RAD: float = deg_to_rad(94.0)
const MAX_DIP_RAD: float = deg_to_rad(66.0)
const MAX_THUMB_CMC_FLEX_RAD: float = deg_to_rad(32.0)
const MAX_THUMB_CMC_OPPOSE_RAD: float = deg_to_rad(22.0)
const MAX_THUMB_MCP_RAD: float = deg_to_rad(52.0)
const MAX_THUMB_IP_RAD: float = deg_to_rad(58.0)

var _pivots: Dictionary = {}
var _rest_quats: Dictionary = {}
var _glow_mats: Array[StandardMaterial3D] = []

var _target_index: float = 0.12
var _target_grip: float = 0.20
var _target_thumb: float = 0.14
var _current_index: float = 0.12
var _current_grip: float = 0.20
var _current_thumb: float = 0.14

var _target_accent: float = 1.0
var _current_accent: float = 1.0
var _initialized: bool = false


func _ready() -> void:
	_cache_pivots_and_materials()
	_current_index = relaxed_index_curl
	_current_grip = relaxed_grip_curl
	_current_thumb = relaxed_thumb_curl
	_target_index = relaxed_index_curl
	_target_grip = relaxed_grip_curl
	_target_thumb = relaxed_thumb_curl
	_apply_curls(_current_index, _current_grip, _current_thumb)
	_initialized = true


func _cache_pivots_and_materials() -> void:
	_pivots.clear()
	_rest_quats.clear()
	_glow_mats.clear()

	for jname: String in FINGER_JOINT_NAMES:
		var node: Node = find_child(jname, true, false)
		if node is Node3D:
			var n3 := node as Node3D
			_pivots[jname] = n3
			_rest_quats[jname] = n3.quaternion

	# Sanitize every GLB hand material for Quest 3 Mobile Vulkan XR (disable clearcoat pipeline variant)
	# and duplicate cyan glow materials so left/right cuff glow intensity can pulse independently.
	var meshes: Array[Node] = find_children("*", "MeshInstance3D", true, false)
	for mnode: Node in meshes:
		var mi := mnode as MeshInstance3D
		if mi.mesh == null:
			continue
		for si: int in mi.mesh.get_surface_count():
			var mat: Material = mi.get_active_material(si)
			if mat is StandardMaterial3D:
				var dup := (mat as StandardMaterial3D).duplicate() as StandardMaterial3D
				dup.clearcoat_enabled = false
				dup.clearcoat = 0.0
				if dup.resource_name.contains("CyanGlow"):
					dup.emission_energy_multiplier = base_accent_energy
					_glow_mats.append(dup)
				mi.set_surface_override_material(si, dup)


func set_input_values(trigger_val: float, grip_val: float, thumb_touch: float = 0.0) -> void:
	var trig: float = clampf(trigger_val, 0.0, 1.0)
	var grip: float = clampf(grip_val, 0.0, 1.0)
	var touch: float = clampf(thumb_touch, 0.0, 1.0)
	_target_index = lerpf(relaxed_index_curl, 0.96, maxf(trig, grip * 0.62))
	_target_grip = lerpf(relaxed_grip_curl, 1.0, maxf(grip, trig * 0.14))
	_target_thumb = lerpf(relaxed_thumb_curl, 0.90, maxf(grip * 0.92, maxf(trig * 0.42, touch * 0.55)))


func set_pose_immediate(index_curl: float, grip_curl: float, thumb_curl: float) -> void:
	if not _initialized:
		_cache_pivots_and_materials()
		_initialized = true
	_target_index = clampf(index_curl, 0.0, 1.0)
	_target_grip = clampf(grip_curl, 0.0, 1.0)
	_target_thumb = clampf(thumb_curl, 0.0, 1.0)
	_current_index = _target_index
	_current_grip = _target_grip
	_current_thumb = _target_thumb
	_apply_curls(_current_index, _current_grip, _current_thumb)


func set_accent_intensity(multiplier: float) -> void:
	_target_accent = clampf(multiplier, 0.25, 3.0)


func get_pivot_count() -> int:
	return _pivots.size()


func get_current_curls() -> Vector3:
	return Vector3(_current_index, _current_grip, _current_thumb)


func _process(delta: float) -> void:
	var k_curl: float = 1.0 - exp(-curl_lerp_speed * delta)
	var changed: bool = (
		absf(_target_index - _current_index) > 0.0008
		or absf(_target_grip - _current_grip) > 0.0008
		or absf(_target_thumb - _current_thumb) > 0.0008
	)
	if changed:
		_current_index = lerpf(_current_index, _target_index, k_curl)
		_current_grip = lerpf(_current_grip, _target_grip, k_curl)
		_current_thumb = lerpf(_current_thumb, _target_thumb, k_curl)
		_apply_curls(_current_index, _current_grip, _current_thumb)

	if not _glow_mats.is_empty() and absf(_target_accent - _current_accent) > 0.002:
		var k_acc: float = 1.0 - exp(-accent_lerp_speed * delta)
		_current_accent = lerpf(_current_accent, _target_accent, k_acc)
		var energy: float = base_accent_energy * _current_accent
		for gmat: StandardMaterial3D in _glow_mats:
			gmat.emission_energy_multiplier = energy


func _apply_curls(index_curl: float, grip_curl: float, thumb_curl: float) -> void:
	# Index leads on trigger; middle/ring/pinky cascade slightly for organic fist closure.
	_set_finger_curl("Index", index_curl)
	_set_finger_curl("Middle", clampf(grip_curl * 0.96 + index_curl * 0.06, 0.0, 1.0))
	_set_finger_curl("Ring", clampf(grip_curl * 1.00, 0.0, 1.0))
	_set_finger_curl("Pinky", clampf(grip_curl * 1.04, 0.0, 1.0))

	# Thumb flexion + gentle palmar opposition across palm centerline
	var oppose_sign: float = -1.0 if is_left else 1.0
	var cmc: Node3D = _pivots.get("Thumb_CMC")
	if cmc != null:
		var rq: Quaternion = _rest_quats["Thumb_CMC"]
		var q_flex := Quaternion(Vector3.RIGHT, -thumb_curl * MAX_THUMB_CMC_FLEX_RAD)
		var q_oppose := Quaternion(Vector3.UP, oppose_sign * thumb_curl * MAX_THUMB_CMC_OPPOSE_RAD)
		cmc.quaternion = rq * q_oppose * q_flex
	_apply_joint_flex("Thumb_MCP", thumb_curl * MAX_THUMB_MCP_RAD)
	_apply_joint_flex("Thumb_IP", thumb_curl * MAX_THUMB_IP_RAD)


func _set_finger_curl(prefix: String, curl: float) -> void:
	var c: float = clampf(curl, 0.0, 1.0)
	_apply_joint_flex("%s_MCP" % prefix, c * MAX_MCP_RAD)
	_apply_joint_flex("%s_PIP" % prefix, c * MAX_PIP_RAD)
	_apply_joint_flex("%s_DIP" % prefix, c * MAX_DIP_RAD)


func _apply_joint_flex(joint_name: String, angle_rad: float) -> void:
	var pivot: Node3D = _pivots.get(joint_name)
	if pivot == null:
		return
	var rest_q: Quaternion = _rest_quats[joint_name]
	# Local -X rotation bends a finger pointing forward along -Z downward into the palm (-Y).
	pivot.quaternion = rest_q * Quaternion(Vector3.RIGHT, -angle_rad)
