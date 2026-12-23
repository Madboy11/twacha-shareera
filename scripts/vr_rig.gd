class_name VRRig
extends XROrigin3D

signal vr_mode_changed(is_active: bool)
signal body_rotate_delta(radians: float)
signal toggle_auto_rotate_requested()
signal reset_body_requested()
signal primary_trigger_pressed(hand: StringName, origin: Vector3, direction: Vector3)

@export var move_speed: float = 2.4
@export var snap_turn_deg: float = 30.0
@export_range(0.05, 0.5, 0.01) var stick_deadzone: float = 0.15
@export_range(0.4, 0.95, 0.05) var snap_turn_threshold: float = 0.70
@export_range(0.1, 0.6, 0.05) var snap_turn_reset: float = 0.35
@export var grip_threshold: float = 0.55
@export var grip_rotate_sensitivity: float = 3.2
@export var show_aim_ray: bool = true

@export_group("Desktop Fallback")
@export var desktop_eye_height: float = 1.65
@export var desktop_start_pitch_deg: float = -8.5
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch_deg: float = -75.0
@export var max_pitch_deg: float = 75.0

@onready var xr_camera: XRCamera3D = $XRCamera3D
@onready var left_controller: XRController3D = $LeftController
@onready var right_controller: XRController3D = $RightController
@onready var left_aim_ray: MeshInstance3D = $LeftController/AimRay
@onready var right_aim_ray: MeshInstance3D = $RightController/AimRay

var zone_center: Vector2 = Vector2.ZERO
var walk_radius: float = 7.0710678
var min_body_distance: float = 0.75
var is_vr_active: bool = false

var _xr_interface: OpenXRInterface = null
var _spawn_origin_xz: Vector2 = Vector2(0.0, 2.65)
var _snap_turn_armed: bool = true
var _boundary_haptic_cooldown: float = 0.0
var _grab_hand: XRController3D = null
var _last_grab_pos: Vector3 = Vector3.ZERO
var _rmb_looking: bool = false
var _desktop_pitch_rad: float = 0.0
var _desktop_yaw_rad: float = 0.0


func _ready() -> void:
	_spawn_origin_xz = Vector2(global_position.x, global_position.z)
	_desktop_pitch_rad = deg_to_rad(desktop_start_pitch_deg)
	_desktop_yaw_rad = rotation.y
	xr_camera.make_current()

	left_controller.button_pressed.connect(_on_left_button_pressed)
	right_controller.button_pressed.connect(_on_right_button_pressed)

	_init_xr()
	_enforce_head_bounds()


func configure_bounds(center: Vector2, max_walk_radius: float, body_keepout: float) -> void:
	zone_center = center
	walk_radius = maxf(max_walk_radius, 0.1)
	min_body_distance = clampf(body_keepout, 0.0, walk_radius * 0.9)
	_enforce_head_bounds()


func get_head_position() -> Vector3:
	return xr_camera.global_position if xr_camera != null else global_position


func recenter_to_spawn() -> void:
	var to_center: Vector2 = zone_center - _spawn_origin_xz
	if to_center.length_squared() > 0.0001:
		var target_yaw: float = atan2(-to_center.x, -to_center.y)
		if is_vr_active:
			var head_fwd: Vector3 = -xr_camera.global_transform.basis.z
			var current_head_yaw: float = atan2(-head_fwd.x, -head_fwd.z)
			_rotate_origin_around_head(wrapf(target_yaw - current_head_yaw, -PI, PI))
		else:
			rotation.y = target_yaw
			_desktop_yaw_rad = target_yaw
			_desktop_pitch_rad = deg_to_rad(desktop_start_pitch_deg)
			xr_camera.rotation = Vector3(_desktop_pitch_rad, 0.0, 0.0)

	var head_offset_xz := Vector2(
		xr_camera.global_position.x - global_position.x,
		xr_camera.global_position.z - global_position.z
	)
	global_position.x = _spawn_origin_xz.x - head_offset_xz.x
	global_position.z = _spawn_origin_xz.y - head_offset_xz.y

	_enforce_head_bounds()


func _init_xr() -> void:
	if DisplayServer.get_name() == "headless":
		_activate_desktop()
		return

	_xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if _xr_interface == null:
		_activate_desktop()
		return

	if _xr_interface.is_initialized() or _xr_interface.initialize():
		_activate_vr()
	else:
		_activate_desktop()


func _activate_vr() -> void:
	is_vr_active = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true

	var supported_modes: Array = _xr_interface.get_supported_environment_blend_modes()
	if XRInterface.XR_ENV_BLEND_MODE_OPAQUE in supported_modes:
		_xr_interface.set_environment_blend_mode(XRInterface.XR_ENV_BLEND_MODE_OPAQUE)

	if not _xr_interface.session_stopping.is_connected(_on_xr_session_stopping):
		_xr_interface.session_stopping.connect(_on_xr_session_stopping)
	if not _xr_interface.pose_recentered.is_connected(_on_xr_pose_recentered):
		_xr_interface.pose_recentered.connect(_on_xr_pose_recentered)

	xr_camera.position = Vector3.ZERO
	xr_camera.rotation = Vector3.ZERO
	left_controller.show_when_tracked = true
	right_controller.show_when_tracked = true
	left_aim_ray.visible = show_aim_ray
	right_aim_ray.visible = show_aim_ray

	vr_mode_changed.emit(true)


func _activate_desktop() -> void:
	is_vr_active = false
	if get_viewport() != null:
		get_viewport().use_xr = false

	xr_camera.position = Vector3(0.0, desktop_eye_height, 0.0)
	xr_camera.rotation = Vector3(_desktop_pitch_rad, 0.0, 0.0)
	left_controller.visible = false
	right_controller.visible = false
	left_controller.show_when_tracked = false
	right_controller.show_when_tracked = false
	left_aim_ray.visible = false
	right_aim_ray.visible = false

	vr_mode_changed.emit(false)


func _on_xr_session_stopping() -> void:
	_grab_hand = null


func _on_xr_pose_recentered() -> void:
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	_enforce_head_bounds()


func _unhandled_input(event: InputEvent) -> void:
	if is_vr_active:
		return

	if event is InputEventKey:
		var key_event := event as InputEventKey
		if not key_event.pressed or key_event.echo:
			return
		match key_event.keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
				_rmb_looking = false
			KEY_SPACE:
				toggle_auto_rotate_requested.emit()
			KEY_R:
				if key_event.shift_pressed:
					reset_body_requested.emit()
				else:
					recenter_to_spawn()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_looking = mb.pressed
	elif event is InputEventMouseMotion:
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _rmb_looking:
			var mm := event as InputEventMouseMotion
			_desktop_yaw_rad -= mm.relative.x * mouse_sensitivity
			rotation.y = _desktop_yaw_rad
			_desktop_pitch_rad = clampf(
				_desktop_pitch_rad - mm.relative.y * mouse_sensitivity,
				deg_to_rad(min_pitch_deg),
				deg_to_rad(max_pitch_deg)
			)
			xr_camera.rotation.x = _desktop_pitch_rad


func _process(delta: float) -> void:
	if _boundary_haptic_cooldown > 0.0:
		_boundary_haptic_cooldown = maxf(0.0, _boundary_haptic_cooldown - delta)

	if is_vr_active:
		_process_vr_input(delta)
	else:
		_process_desktop_move(delta)

	_enforce_head_bounds()


func _process_vr_input(delta: float) -> void:
	left_aim_ray.visible = show_aim_ray
	right_aim_ray.visible = show_aim_ray

	# 1. Left thumbstick: head-yaw-relative locomotion
	var move_stick: Vector2 = left_controller.get_vector2("primary")
	var move_mag: float = move_stick.length()
	if move_mag > stick_deadzone:
		var scaled: float = clampf((move_mag - stick_deadzone) / (1.0 - stick_deadzone), 0.0, 1.0)
		var stick_dir: Vector2 = (move_stick / move_mag) * scaled
		var head_basis: Basis = xr_camera.global_transform.basis
		var forward := Vector3(-head_basis.z.x, 0.0, -head_basis.z.z).normalized()
		var right := Vector3(head_basis.x.x, 0.0, head_basis.x.z).normalized()
		var move_vec: Vector3 = (right * stick_dir.x + forward * stick_dir.y) * move_speed * delta
		global_position.x += move_vec.x
		global_position.z += move_vec.z

		var hit_edge: bool = _enforce_head_bounds()
		if hit_edge and _boundary_haptic_cooldown <= 0.0:
			_pulse_haptic(left_controller, 0.25, 0.05)
			_boundary_haptic_cooldown = 0.28

	# 2. Right thumbstick X: comfort snap turn around the player's real head position
	var turn_x: float = right_controller.get_vector2("primary").x
	if _snap_turn_armed:
		if absf(turn_x) >= snap_turn_threshold:
			var turn_rad: float = -signf(turn_x) * deg_to_rad(snap_turn_deg)
			_rotate_origin_around_head(turn_rad)
			_pulse_haptic(right_controller, 0.20, 0.04)
			_snap_turn_armed = false
	elif absf(turn_x) <= snap_turn_reset:
		_snap_turn_armed = true

	# 3. Either Grip: hold and sweep horizontally to rotate the floating body
	_process_grip_rotate()


func _process_grip_rotate() -> void:
	var right_gripped: bool = right_controller.get_float("grip") >= grip_threshold
	var left_gripped: bool = left_controller.get_float("grip") >= grip_threshold

	if _grab_hand != null:
		var still_held: bool = (_grab_hand == right_controller and right_gripped) or (_grab_hand == left_controller and left_gripped)
		if not still_held:
			_grab_hand = null
			return
		var cur_pos: Vector3 = _grab_hand.global_position
		var delta_pos: Vector3 = cur_pos - _last_grab_pos
		_last_grab_pos = cur_pos
		var cam_right := Vector3(xr_camera.global_transform.basis.x.x, 0.0, xr_camera.global_transform.basis.x.z)
		if cam_right.length_squared() > 0.0001:
			cam_right = cam_right.normalized()
			var horiz_sweep: float = delta_pos.dot(cam_right)
			if absf(horiz_sweep) > 0.0005:
				body_rotate_delta.emit(horiz_sweep * grip_rotate_sensitivity)
		return

	if right_gripped:
		_grab_hand = right_controller
		_last_grab_pos = right_controller.global_position
		_pulse_haptic(right_controller, 0.18, 0.04)
	elif left_gripped:
		_grab_hand = left_controller
		_last_grab_pos = left_controller.global_position
		_pulse_haptic(left_controller, 0.18, 0.04)


func _process_desktop_move(delta: float) -> void:
	var x: float = 0.0
	var y: float = 0.0
	if Input.is_physical_key_pressed(KEY_A) or Input.is_action_pressed("ui_left"):
		x -= 1.0
	if Input.is_physical_key_pressed(KEY_D) or Input.is_action_pressed("ui_right"):
		x += 1.0
	if Input.is_physical_key_pressed(KEY_W) or Input.is_action_pressed("ui_up"):
		y -= 1.0
	if Input.is_physical_key_pressed(KEY_S) or Input.is_action_pressed("ui_down"):
		y += 1.0

	if is_zero_approx(x) and is_zero_approx(y):
		return

	var input_vec := Vector2(x, y)
	if input_vec.length_squared() > 1.0:
		input_vec = input_vec.normalized()

	var move_dir: Vector3 = transform.basis * Vector3(input_vec.x, 0.0, input_vec.y)
	move_dir.y = 0.0
	if move_dir.length_squared() > 0.0001:
		move_dir = move_dir.normalized()
		global_position.x += move_dir.x * move_speed * delta
		global_position.z += move_dir.z * move_speed * delta


func _on_left_button_pressed(action_name: String) -> void:
	match action_name:
		"ax_button":
			_pulse_haptic(left_controller, 0.25, 0.05)
			toggle_auto_rotate_requested.emit()
		"trigger_click":
			_pulse_haptic(left_controller, 0.18, 0.04)
			primary_trigger_pressed.emit(&"left", left_controller.global_position, -left_controller.global_transform.basis.z)


func _on_right_button_pressed(action_name: String) -> void:
	match action_name:
		"ax_button":
			_pulse_haptic(right_controller, 0.25, 0.05)
			toggle_auto_rotate_requested.emit()
		"by_button":
			_pulse_haptic(right_controller, 0.30, 0.07)
			reset_body_requested.emit()
		"primary_click":
			_pulse_haptic(right_controller, 0.30, 0.06)
			recenter_to_spawn()
		"trigger_click":
			_pulse_haptic(right_controller, 0.18, 0.04)
			primary_trigger_pressed.emit(&"right", right_controller.global_position, -right_controller.global_transform.basis.z)


func _rotate_origin_around_head(angle_rad: float) -> void:
	var head_before: Vector3 = xr_camera.global_position
	rotate_y(angle_rad)
	var head_after: Vector3 = xr_camera.global_position
	global_position.x += head_before.x - head_after.x
	global_position.z += head_before.z - head_after.z


func _enforce_head_bounds() -> bool:
	if xr_camera == null:
		return false
	var head_xz := Vector2(xr_camera.global_position.x, xr_camera.global_position.z)
	var offset: Vector2 = head_xz - zone_center
	var dist: float = offset.length()

	if dist > walk_radius:
		var clamped_xz: Vector2 = zone_center + (offset / dist) * walk_radius
		global_position.x += clamped_xz.x - head_xz.x
		global_position.z += clamped_xz.y - head_xz.y
		return true

	if min_body_distance > 0.0 and dist < min_body_distance:
		var dir: Vector2 = (offset / dist) if dist > 0.0001 else Vector2(0.0, 1.0)
		var clamped_xz: Vector2 = zone_center + dir * min_body_distance
		global_position.x += clamped_xz.x - head_xz.x
		global_position.z += clamped_xz.y - head_xz.y
		return true

	return false


func _pulse_haptic(controller: XRController3D, amplitude: float, duration_sec: float) -> void:
	if controller != null and is_vr_active:
		controller.trigger_haptic_pulse("haptic", 0.0, amplitude, duration_sec, 0.0)
