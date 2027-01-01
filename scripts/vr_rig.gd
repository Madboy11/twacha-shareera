class_name VRRig
extends XROrigin3D

signal vr_mode_changed(is_active: bool)
signal label_hover_changed(index: int)
signal label_selected(index: int)
signal ui_collider_hovered(collider: Object, hit_pos: Vector3)
signal ui_collider_clicked(collider: Object, hit_pos: Vector3)
signal info_panel_toggled(is_open: bool)
signal hand_tracking_state_changed(is_left: bool, is_bare_hand: bool)
signal block_grab_started(hand_count: int)
signal block_grab_ended()
signal shortcut_action_requested(action_id: String)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")
const BARE_HAND_TRACKING_SOURCE_UNOBSTRUCTED: int = 1 # XRHandTracker.HAND_TRACKING_SOURCE_UNOBSTRUCTED
const HAND_TRACKER_LEFT: StringName = &"/user/hand_tracker/left"
const HAND_TRACKER_RIGHT: StringName = &"/user/hand_tracker/right"
const HAND_JOINT_PALM: int = 0
const HAND_JOINT_THUMB_TIP: int = 5
const HAND_JOINT_INDEX_FINGER_TIP: int = 10
const HAND_JOINT_FLAG_ORIENTATION_VALID: int = 1
const HAND_JOINT_FLAG_POSITION_VALID: int = 4
const GRIP_PRESS_THRESHOLD: float = 0.72
const GRIP_RELEASE_THRESHOLD: float = 0.45
const PINCH_PRESS_DIST_M: float = 0.028
const PINCH_RELEASE_DIST_M: float = 0.045

@export var move_speed: float = 2.6
@export var snap_turn_deg: float = 30.0
@export var head_collision_radius: float = 0.28
@export_range(0.05, 0.5, 0.01) var stick_deadzone: float = 0.15
@export_range(0.4, 0.95, 0.05) var snap_turn_threshold: float = 0.70
@export_range(0.1, 0.6, 0.05) var snap_turn_reset: float = 0.35
@export var show_aim_ray: bool = true
@export var default_ray_length: float = 2.2
@export var max_ray_length: float = 6.0
@export_range(0.75, 1.5, 0.05) var vr_render_target_multiplier: float = 1.25
@export_range(1.25, 1.90, 0.01) var target_eye_height: float = 1.62

@export_group("Desktop Fallback")
@export var desktop_eye_height: float = 1.65
@export var desktop_start_pitch_deg: float = 1.5
@export var mouse_sensitivity: float = 0.0022
@export var min_pitch_deg: float = -75.0
@export var max_pitch_deg: float = 75.0

@onready var xr_camera: XRCamera3D = $XRCamera3D
@onready var left_controller: XRController3D = $LeftController
@onready var right_controller: XRController3D = $RightController
@onready var left_aim_ray: MeshInstance3D = $LeftController/AimRay
@onready var right_aim_ray: MeshInstance3D = $RightController/AimRay
@onready var left_raycast: RayCast3D = $LeftController/AimRayCast
@onready var right_raycast: RayCast3D = $RightController/AimRayCast
@onready var left_hand_visual: VRHandVisual = $LeftController/HandVisual
@onready var right_hand_visual: VRHandVisual = $RightController/HandVisual
@onready var info_panel: ControllerInfoPanel = $LeftController/InfoPanelMount/ControllerInfoPanel

var zone_center: Vector2 = Vector2.ZERO
var room_bounds: Rect2 = Rect2(-5.0, -4.8, 10.0, 9.6)
var obstacle_rects: Array[Rect2] = []
var min_body_distance: float = 0.78
var is_vr_active: bool = false

var _xr_interface: OpenXRInterface = null
var _spawn_origin_xz: Vector2 = Vector2(0.0, 3.65)
var _snap_turn_armed: bool = true
var _boundary_haptic_cooldown: float = 0.0
var _rmb_looking: bool = false
var _desktop_pitch_rad: float = 0.0
var _desktop_yaw_rad: float = 0.0
var _hovered_index: int = -1
var _left_hovered: int = -1
var _right_hovered: int = -1
var _left_hit_col: Object = null
var _left_hit_pos: Vector3 = Vector3.ZERO
var _right_hit_col: Object = null
var _right_hit_pos: Vector3 = Vector3.ZERO
var _active_ui_col: Object = null
var _info_panel_open: bool = true
var _bare_hand_tracking_supported: bool = false
var _bare_hand_tracking_enabled: bool = true
var _left_bare_hand_mesh: Node3D = null
var _right_bare_hand_mesh: Node3D = null
var _left_bare_hand_active: bool = false
var _right_bare_hand_active: bool = false

var _left_grip_node: XRNode3D = null
var _right_grip_node: XRNode3D = null
var _grabbable_block: SkinLayerBlock = null
var _left_grip_held: bool = false
var _right_grip_held: bool = false
var _grab_left_active: bool = false
var _grab_right_active: bool = false
var _grab_left_in_prox: bool = false
var _grab_right_in_prox: bool = false
var _grab_start_left_pose: Transform3D = Transform3D.IDENTITY
var _grab_start_right_pose: Transform3D = Transform3D.IDENTITY
var _grab_start_block_pos: Vector3 = Vector3.ZERO
var _grab_start_block_quat: Quaternion = Quaternion.IDENTITY
var _grab_start_block_scale: float = 1.0

var _desktop_grab_active: bool = false
var _desktop_grab_move: bool = false
var _desktop_grab_pos: Vector3 = Vector3.ZERO
var _desktop_grab_quat: Quaternion = Quaternion.IDENTITY
var _desktop_grab_scale: float = 1.0
var _desktop_hovering_block: bool = false
var _desktop_hint_halo_active: bool = false


func _ready() -> void:
	_spawn_origin_xz = Vector2(global_position.x, global_position.z)
	_desktop_pitch_rad = deg_to_rad(desktop_start_pitch_deg)
	_desktop_yaw_rad = rotation.y
	xr_camera.make_current()

	left_controller.button_pressed.connect(_on_left_button_pressed)
	right_controller.button_pressed.connect(_on_right_button_pressed)

	if info_panel != null:
		_info_panel_open = info_panel.open_by_default
		if not info_panel.haptic_requested.is_connected(_on_info_panel_haptic):
			info_panel.haptic_requested.connect(_on_info_panel_haptic)

	_setup_grip_pose_nodes()
	_setup_optional_bare_hand_tracking()
	_init_xr()
	_enforce_head_bounds()


func configure_room_bounds(bounds: Rect2, obstacles: Array[Rect2], center: Vector2, body_keepout: float) -> void:
	room_bounds = bounds
	obstacle_rects = obstacles.duplicate()
	zone_center = center
	min_body_distance = maxf(body_keepout, 0.0)
	_enforce_head_bounds()


func set_scene_info(entry: Dictionary, is_active_scene: bool) -> void:
	if info_panel != null:
		info_panel.set_scene_info(entry, is_active_scene)


func set_chapter_data(chapter: ChapterData, is_active_scene: bool = true, total_chapters: int = 12) -> void:
	if info_panel != null:
		info_panel.set_chapter_data(chapter, is_active_scene, total_chapters)


func bind_audio_director(director: AudioDirector) -> void:
	if info_panel != null:
		info_panel.bind_audio_director(director)


func get_info_panel() -> ControllerInfoPanel:
	return info_panel


func _on_info_panel_haptic(amplitude: float, duration_sec: float) -> void:
	_pulse_haptic(right_controller, amplitude, duration_sec)


func toggle_info_panel() -> bool:
	if info_panel != null:
		_info_panel_open = info_panel.toggle_open()
	else:
		_info_panel_open = not _info_panel_open
	info_panel_toggled.emit(_info_panel_open)
	return _info_panel_open


func is_info_panel_open() -> bool:
	return _info_panel_open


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
	_recenter_eye_height()

	_enforce_head_bounds()


func _recenter_eye_height() -> void:
	if not is_vr_active or xr_camera == null:
		global_position.y = 0.0
		return
	var local_head_y: float = xr_camera.position.y
	if local_head_y >= 0.25 and local_head_y <= 2.40:
		global_position.y = clampf(target_eye_height - local_head_y, -0.45, 0.90)


func _init_xr() -> void:
	if DisplayServer.get_name() == "headless":
		_activate_desktop()
		return

	_xr_interface = XRServer.find_interface("OpenXR") as OpenXRInterface
	if _xr_interface == null:
		_activate_desktop()
		return

	_xr_interface.render_target_size_multiplier = vr_render_target_multiplier
	if _xr_interface.is_initialized() or _xr_interface.initialize():
		_activate_vr()
	else:
		_activate_desktop()


func _activate_vr() -> void:
	is_vr_active = true
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	get_viewport().use_xr = true
	_xr_interface.render_target_size_multiplier = vr_render_target_multiplier
	if _xr_interface.is_foveation_supported():
		_xr_interface.foveation_level = 0
		_xr_interface.foveation_dynamic = false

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
	left_raycast.enabled = true
	right_raycast.enabled = true
	if left_hand_visual != null:
		left_hand_visual.visible = not _left_bare_hand_active
	if right_hand_visual != null:
		right_hand_visual.visible = not _right_bare_hand_active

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
	left_raycast.enabled = false
	right_raycast.enabled = false
	if left_hand_visual != null:
		left_hand_visual.visible = false
	if right_hand_visual != null:
		right_hand_visual.visible = false
	_set_bare_hand_visible(true, false)
	_set_bare_hand_visible(false, false)

	vr_mode_changed.emit(false)


func _on_xr_session_stopping() -> void:
	_set_hovered_index(-1, null)


func _on_xr_pose_recentered() -> void:
	XRServer.center_on_hmd(XRServer.RESET_BUT_KEEP_TILT, true)
	_recenter_eye_height()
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
			KEY_R:
				recenter_to_spawn()
			KEY_TAB, KEY_I:
				toggle_info_panel()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.shift_pressed and _try_begin_desktop_grab(mb.ctrl_pressed):
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return
			if not mb.pressed and _desktop_grab_active:
				_end_desktop_grab()
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
				return
			if mb.pressed:
				var hit_info: Dictionary = _raycast_desktop_ui()
				var col: Object = hit_info.get("collider")
				var hit_pos: Vector3 = hit_info.get("position", Vector3.ZERO)
				if col is Area3D and (col as Area3D).has_meta("chapter_index"):
					var hit_idx: int = int((col as Area3D).get_meta("chapter_index"))
					_set_hovered_index(hit_idx, null)
					if SceneCatalog.is_chapter_available(hit_idx):
						label_selected.emit(hit_idx)
				elif col != null:
					ui_collider_clicked.emit(col, hit_pos)
				elif Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
					Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if _try_desktop_wheel_scale(1.10):
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if _try_desktop_wheel_scale(1.0 / 1.10):
				if get_viewport() != null:
					get_viewport().set_input_as_handled()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_rmb_looking = mb.pressed
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if _desktop_grab_active:
			_update_desktop_grab(mm.relative, mm.ctrl_pressed or _desktop_grab_move)
			if get_viewport() != null:
				get_viewport().set_input_as_handled()
			return
		if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED or _rmb_looking:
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
		_update_hand_visuals()
		_process_vr_grab()
		_update_vr_label_rays()
	else:
		_process_desktop_move(delta)
		_update_desktop_block_hover()
		var hit_info: Dictionary = _raycast_desktop_ui()
		var col: Object = hit_info.get("collider")
		var hit_pos: Vector3 = hit_info.get("position", Vector3.ZERO)
		if col is Area3D and (col as Area3D).has_meta("chapter_index"):
			_set_hovered_index(int((col as Area3D).get_meta("chapter_index")), null)
			_set_active_ui_collider(null, Vector3.ZERO)
		else:
			_set_hovered_index(-1, null)
			_set_active_ui_collider(col, hit_pos)

	_enforce_head_bounds()


func _process_vr_input(delta: float) -> void:
	left_aim_ray.visible = show_aim_ray
	right_aim_ray.visible = show_aim_ray

	# Left thumbstick: head-yaw-relative locomotion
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

	# Right thumbstick X: comfort snap turn; Right thumbstick Y: scroll open wrist slate transcript
	# Dominant-axis gating prevents diagonal thumbstick pushes from triggering both at once.
	var right_stick: Vector2 = right_controller.get_vector2("primary")
	var slate_open: bool = info_panel != null and info_panel.is_open
	var turn_dominant: bool = (not slate_open) or (absf(right_stick.x) > absf(right_stick.y))
	var turn_x: float = right_stick.x
	if _snap_turn_armed:
		if turn_dominant and absf(turn_x) >= snap_turn_threshold:
			var turn_rad: float = -signf(turn_x) * deg_to_rad(snap_turn_deg)
			_rotate_origin_around_head(turn_rad)
			_pulse_haptic(right_controller, 0.20, 0.04)
			_snap_turn_armed = false
	elif absf(turn_x) <= snap_turn_reset:
		_snap_turn_armed = true

	if slate_open and absf(right_stick.y) > stick_deadzone and absf(right_stick.y) >= absf(right_stick.x):
		var sy: float = clampf((absf(right_stick.y) - stick_deadzone) / (1.0 - stick_deadzone), 0.0, 1.0)
		info_panel.scroll_transcript(-signf(right_stick.y) * sy * 420.0 * delta, true)

	# Continuous trigger drag forwarding for VR wrist slate seek bar
	if info_panel != null and info_panel.is_open:
		var r_drag: bool = right_controller.get_float("trigger") > 0.65
		if r_drag and _right_hit_col != null:
			info_panel.handle_ray_collider(_right_hit_col, false, _right_hit_pos, true)


func _update_vr_label_rays() -> void:
	var right_hit: Dictionary = _sample_controller_ray_info(right_raycast, right_aim_ray)
	var left_hit: Dictionary = _sample_controller_ray_info(left_raycast, left_aim_ray)
	_right_hit_col = right_hit.get("collider")
	_right_hit_pos = right_hit.get("position", Vector3.ZERO)
	_left_hit_col = left_hit.get("collider")
	_left_hit_pos = left_hit.get("position", Vector3.ZERO)
	_right_hovered = int(right_hit.get("chapter_index", -1))
	_left_hovered = int(left_hit.get("chapter_index", -1))

	if _right_hovered >= 0:
		_set_hovered_index(_right_hovered, right_controller)
		_set_active_ui_collider(null, Vector3.ZERO)
	elif _left_hovered >= 0:
		_set_hovered_index(_left_hovered, left_controller)
		_set_active_ui_collider(null, Vector3.ZERO)
	elif _right_hit_col != null:
		_set_hovered_index(-1, null)
		_set_active_ui_collider(_right_hit_col, _right_hit_pos)
	elif _left_hit_col != null:
		_set_hovered_index(-1, null)
		_set_active_ui_collider(_left_hit_col, _left_hit_pos)
	else:
		_set_hovered_index(-1, null)
		_set_active_ui_collider(null, Vector3.ZERO)


func _sample_controller_ray_info(ray: RayCast3D, visual: MeshInstance3D) -> Dictionary:
	ray.force_raycast_update()
	var ray_len: float = default_ray_length
	var hit_idx: int = -1
	var hit_col: Object = null
	var hit_pos: Vector3 = Vector3.ZERO

	if ray.is_colliding():
		var col: Object = ray.get_collider()
		if col is Area3D and (col as Area3D).is_visible_in_tree():
			var area := col as Area3D
			hit_col = area
			hit_pos = ray.get_collision_point()
			ray_len = clampf(ray.global_position.distance_to(hit_pos), 0.12, max_ray_length)
			if area.has_meta("chapter_index"):
				hit_idx = int(area.get_meta("chapter_index"))

	visual.scale = Vector3(1.0, ray_len, 1.0)
	visual.position.z = -ray_len * 0.5
	return {"chapter_index": hit_idx, "collider": hit_col, "position": hit_pos}


func _raycast_desktop_ui() -> Dictionary:
	if xr_camera == null or get_world_3d() == null:
		return {}
	var vp: Viewport = get_viewport()
	if vp == null:
		return {}
	var screen_pos: Vector2 = (vp.get_visible_rect().size * 0.5) if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else vp.get_mouse_position()
	var origin: Vector3 = xr_camera.project_ray_origin(screen_pos)
	var dir: Vector3 = xr_camera.project_ray_normal(screen_pos)
	var query := PhysicsRayQueryParameters3D.create(origin, origin + dir * 12.0, UI_LAYER_BIT)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	if not hit.is_empty():
		var col: Object = hit.get("collider")
		if col is Area3D and (col as Area3D).is_visible_in_tree():
			return {"collider": col, "position": hit.get("position", Vector3.ZERO)}
	return {}


func _set_active_ui_collider(col: Object, hit_pos: Vector3) -> void:
	if col == _active_ui_col:
		return
	_active_ui_col = col
	ui_collider_hovered.emit(_active_ui_col, hit_pos)


func _set_hovered_index(index: int, controller: XRController3D) -> void:
	if index == _hovered_index:
		return
	_hovered_index = index
	if _hovered_index >= 0 and controller != null:
		_pulse_haptic(controller, 0.14, 0.025)
	label_hover_changed.emit(_hovered_index)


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
		"menu_button":
			_pulse_haptic(left_controller, 0.22, 0.045)
			toggle_info_panel()
		"ax_button": # Left X: Previous chapter
			_pulse_haptic(left_controller, 0.24, 0.040)
			shortcut_action_requested.emit("prev")
		"by_button": # Left Y: Explode / Assemble toggle
			_pulse_haptic(left_controller, 0.24, 0.040)
			shortcut_action_requested.emit("explode")
		"primary_click": # Left Stick Click: Mute / Unmute audio
			_pulse_haptic(left_controller, 0.22, 0.040)
			shortcut_action_requested.emit("mute")
		"trigger_click":
			if _grab_left_active:
				return
			if _left_hovered >= 0:
				if not SceneCatalog.is_chapter_available(_left_hovered):
					_pulse_haptic(left_controller, 0.08, 0.025)
					return
				_pulse_haptic(left_controller, 0.32, 0.05)
				label_selected.emit(_left_hovered)
			elif _left_hit_col != null:
				_pulse_haptic(left_controller, 0.26, 0.04)
				ui_collider_clicked.emit(_left_hit_col, _left_hit_pos)


func _on_right_button_pressed(action_name: String) -> void:
	match action_name:
		"ax_button": # Right A: Next chapter
			_pulse_haptic(right_controller, 0.24, 0.040)
			shortcut_action_requested.emit("next")
		"by_button": # Right B: Return to Hub (Scene 01)
			_pulse_haptic(right_controller, 0.24, 0.040)
			shortcut_action_requested.emit("hub")
		"primary_click": # Right Stick Click: Reset object pose (Meta hold handles recenter)
			_pulse_haptic(right_controller, 0.26, 0.050)
			shortcut_action_requested.emit("reset_pose")
		"trigger_click":
			if _grab_right_active:
				return
			if _right_hovered >= 0:
				if not SceneCatalog.is_chapter_available(_right_hovered):
					_pulse_haptic(right_controller, 0.08, 0.025)
					return
				_pulse_haptic(right_controller, 0.32, 0.05)
				label_selected.emit(_right_hovered)
			elif _right_hit_col != null:
				_pulse_haptic(right_controller, 0.26, 0.04)
				ui_collider_clicked.emit(_right_hit_col, _right_hit_pos)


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
	var clamped: Vector2 = head_xz
	var hit: bool = false
	var r: float = head_collision_radius

	# 1. Clamp inside full lab room perimeter (walls)
	var min_x: float = room_bounds.position.x + r
	var max_x: float = room_bounds.end.x - r
	var min_z: float = room_bounds.position.y + r
	var max_z: float = room_bounds.end.y - r
	if clamped.x < min_x:
		clamped.x = min_x
		hit = true
	elif clamped.x > max_x:
		clamped.x = max_x
		hit = true
	if clamped.y < min_z:
		clamped.y = min_z
		hit = true
	elif clamped.y > max_z:
		clamped.y = max_z
		hit = true

	# 2. Push outside lab benches, dissection table, skeleton stand, whiteboard, screens
	# Run 2 passes and avoid pushing from one wall-hugging/L-shaped obstacle into another or outside walls.
	for _pass: int in 2:
		var moved_obs: bool = false
		for rect: Rect2 in obstacle_rects:
			var closest := Vector2(
				clampf(clamped.x, rect.position.x, rect.end.x),
				clampf(clamped.y, rect.position.y, rect.end.y)
			)
			var delta_vec: Vector2 = clamped - closest
			var d2: float = delta_vec.length_squared()
			if d2 < r * r:
				hit = true
				moved_obs = true
				if d2 > 0.000001:
					var d: float = sqrt(d2)
					clamped = closest + (delta_vec / d) * r
				else:
					var candidates: Array[Vector2] = [
						Vector2(rect.position.x - r, clamped.y),
						Vector2(rect.end.x + r, clamped.y),
						Vector2(clamped.x, rect.position.y - r),
						Vector2(clamped.x, rect.end.y + r),
					]
					var best_pos: Vector2 = clamped
					var best_score: float = INF
					for cand: Vector2 in candidates:
						if cand.x < min_x or cand.x > max_x or cand.y < min_z or cand.y > max_z:
							continue
						var penalty: float = 0.0
						for other: Rect2 in obstacle_rects:
							if other != rect and other.has_point(cand):
								penalty = 100.0
								break
						var score: float = clamped.distance_to(cand) + penalty
						if score < best_score:
							best_score = score
							best_pos = cand
					clamped = best_pos
		if not moved_obs:
			break
	clamped.x = clampf(clamped.x, min_x, max_x)
	clamped.y = clampf(clamped.y, min_z, max_z)

	# 3. Keepout circle around the floating body inside the chamber
	var offset: Vector2 = clamped - zone_center
	var dist: float = offset.length()
	if min_body_distance > 0.0 and dist < min_body_distance:
		var dir: Vector2 = (offset / dist) if dist > 0.0001 else Vector2(0.0, 1.0)
		clamped = zone_center + dir * min_body_distance
		hit = true

	if hit:
		global_position.x += clamped.x - head_xz.x
		global_position.z += clamped.y - head_xz.y
	return hit


func set_grabbable_block(block: SkinLayerBlock) -> void:
	if _grabbable_block == block:
		return
	cancel_active_grab()
	_grabbable_block = block


func is_grabbing_block() -> bool:
	return _grab_left_active or _grab_right_active or _desktop_grab_active


func cancel_active_grab(snap_block: bool = true) -> void:
	var was_grabbing: bool = is_grabbing_block()
	_left_grip_held = false
	_right_grip_held = false
	_grab_left_active = false
	_grab_right_active = false
	_grab_left_in_prox = false
	_grab_right_in_prox = false
	_desktop_grab_active = false
	_desktop_grab_move = false
	_desktop_hovering_block = false
	_desktop_hint_halo_active = false
	if left_hand_visual != null:
		left_hand_visual.set_accent_intensity(1.0)
	if right_hand_visual != null:
		right_hand_visual.set_accent_intensity(1.0)
	if snap_block and _grabbable_block != null:
		_grabbable_block.cancel_grab()
	if was_grabbing:
		block_grab_ended.emit()


func _setup_grip_pose_nodes() -> void:
	if _left_grip_node == null:
		_left_grip_node = XRNode3D.new()
		_left_grip_node.name = "LeftGripPose"
		_left_grip_node.tracker = &"left_hand"
		_left_grip_node.pose = &"grip"
		_left_grip_node.show_when_tracked = false
		add_child(_left_grip_node)
	if _right_grip_node == null:
		_right_grip_node = XRNode3D.new()
		_right_grip_node.name = "RightGripPose"
		_right_grip_node.tracker = &"right_hand"
		_right_grip_node.pose = &"grip"
		_right_grip_node.show_when_tracked = false
		add_child(_right_grip_node)


func _sample_hand_grab_input(is_left: bool) -> Dictionary:
	var is_bare: bool = _left_bare_hand_active if is_left else _right_bare_hand_active
	var was_held: bool = _left_grip_held if is_left else _right_grip_held
	if is_bare:
		var t_name: StringName = HAND_TRACKER_LEFT if is_left else HAND_TRACKER_RIGHT
		var tracker: Variant = XRServer.get_tracker(t_name)
		if tracker != null and (tracker is Object) and (tracker as Object).is_class("XRHandTracker"):
			var tobj := tracker as Object
			var t_flags: int = int(tobj.call("get_hand_joint_flags", HAND_JOINT_THUMB_TIP))
			var i_flags: int = int(tobj.call("get_hand_joint_flags", HAND_JOINT_INDEX_FINGER_TIP))
			var p_flags: int = int(tobj.call("get_hand_joint_flags", HAND_JOINT_PALM))
			if (t_flags & HAND_JOINT_FLAG_POSITION_VALID) != 0 and (i_flags & HAND_JOINT_FLAG_POSITION_VALID) != 0:
				var t_tf: Transform3D = global_transform * (tobj.call("get_hand_joint_transform", HAND_JOINT_THUMB_TIP) as Transform3D)
				var i_tf: Transform3D = global_transform * (tobj.call("get_hand_joint_transform", HAND_JOINT_INDEX_FINGER_TIP) as Transform3D)
				var pinch_pos: Vector3 = (t_tf.origin + i_tf.origin) * 0.5
				var pinch_dist: float = t_tf.origin.distance_to(i_tf.origin)
				var pinch_basis: Basis = Basis.IDENTITY
				if (p_flags & HAND_JOINT_FLAG_ORIENTATION_VALID) != 0:
					var p_tf: Transform3D = global_transform * (tobj.call("get_hand_joint_transform", HAND_JOINT_PALM) as Transform3D)
					pinch_basis = p_tf.basis.orthonormalized()
				var held: bool = (pinch_dist <= PINCH_RELEASE_DIST_M) if was_held else (pinch_dist <= PINCH_PRESS_DIST_M)
				return {"tracked": true, "held": held, "pose": Transform3D(pinch_basis, pinch_pos)}
		return {"tracked": false, "held": false, "pose": Transform3D.IDENTITY}

	var ctrl: XRController3D = left_controller if is_left else right_controller
	var grip_node: XRNode3D = _left_grip_node if is_left else _right_grip_node
	if ctrl == null:
		return {"tracked": false, "held": false, "pose": Transform3D.IDENTITY}
	var has_ctrl_data: bool = ctrl.get_has_tracking_data()
	var grip_val: float = ctrl.get_float("grip")
	var grip_clk: bool = ctrl.is_button_pressed("grip_click")
	var held: bool = (grip_clk or grip_val > GRIP_RELEASE_THRESHOLD) if was_held else (grip_clk or grip_val >= GRIP_PRESS_THRESHOLD)
	var pose: Transform3D = ctrl.global_transform
	if grip_node != null and grip_node.get_has_tracking_data():
		pose = grip_node.global_transform
		has_ctrl_data = true
	else:
		var t_name_ctrl: StringName = &"left_hand" if is_left else &"right_hand"
		var c_tracker: Variant = XRServer.get_tracker(t_name_ctrl)
		if c_tracker != null and (c_tracker is Object) and (c_tracker as Object).has_method("get_pose"):
			var g_pose: Variant = (c_tracker as Object).call("get_pose", &"grip")
			if g_pose != null and (g_pose is Object) and bool((g_pose as Object).get("has_tracking_data")):
				pose = global_transform * ((g_pose as Object).call("get_adjusted_transform") as Transform3D)
				has_ctrl_data = true
	return {"tracked": has_ctrl_data, "held": held, "pose": Transform3D(pose.basis.orthonormalized(), pose.origin)}


func _process_vr_grab() -> void:
	if _grabbable_block == null or not _grabbable_block.is_visible_in_tree():
		if _grab_left_active or _grab_right_active or _grab_left_in_prox or _grab_right_in_prox:
			cancel_active_grab()
		return
	var l_in: Dictionary = _sample_hand_grab_input(true)
	var r_in: Dictionary = _sample_hand_grab_input(false)
	evaluate_hand_grab_state(
		bool(l_in["held"]),
		l_in["pose"] as Transform3D,
		bool(r_in["held"]),
		r_in["pose"] as Transform3D,
		bool(l_in["tracked"]),
		bool(r_in["tracked"])
	)


func evaluate_hand_grab_state(
	left_held: bool,
	left_pose: Transform3D,
	right_held: bool,
	right_pose: Transform3D,
	left_tracked: bool = true,
	right_tracked: bool = true
) -> void:
	if _grabbable_block == null:
		return

	var prev_left_held: bool = _left_grip_held
	var prev_right_held: bool = _right_grip_held
	_left_grip_held = left_held and left_tracked
	_right_grip_held = right_held and right_tracked

	var l_dist: float = _grabbable_block.get_distance_to_point(left_pose.origin) if left_tracked else INF
	var r_dist: float = _grabbable_block.get_distance_to_point(right_pose.origin) if right_tracked else INF
	var l_near: bool = l_dist <= SkinLayerBlock.GRAB_RADIUS_M
	var r_near: bool = r_dist <= SkinLayerBlock.GRAB_RADIUS_M

	var min_dist: float = minf(l_dist, r_dist)
	var any_near: bool = l_near or r_near

	if l_near and not _grab_left_in_prox and not _grab_left_active:
		_pulse_haptic(left_controller, 0.14, 0.025)
	if r_near and not _grab_right_in_prox and not _grab_right_active:
		_pulse_haptic(right_controller, 0.14, 0.025)
	_grab_left_in_prox = l_near
	_grab_right_in_prox = r_near
	_grabbable_block.set_grab_proximity(any_near, min_dist)

	var new_left_active: bool = _grab_left_active and _left_grip_held
	var new_right_active: bool = _grab_right_active and _right_grip_held
	if _left_grip_held and not prev_left_held and l_near:
		new_left_active = true
	if _right_grip_held and not prev_right_held and r_near:
		new_right_active = true

	var state_changed: bool = (new_left_active != _grab_left_active) or (new_right_active != _grab_right_active)
	var prev_count: int = (1 if _grab_left_active else 0) + (1 if _grab_right_active else 0)
	_grab_left_active = new_left_active
	_grab_right_active = new_right_active
	var cur_count: int = (1 if _grab_left_active else 0) + (1 if _grab_right_active else 0)

	if left_hand_visual != null:
		left_hand_visual.set_accent_intensity(2.35 if _grab_left_active else (1.65 if l_near else 1.0))
	if right_hand_visual != null:
		right_hand_visual.set_accent_intensity(2.35 if _grab_right_active else (1.65 if r_near else 1.0))

	if cur_count == 0:
		if prev_count > 0:
			_grabbable_block.end_grab(true)
			_pulse_haptic(left_controller if not _grab_left_active else null, 0.14, 0.028)
			_pulse_haptic(right_controller if not _grab_right_active else null, 0.14, 0.028)
			block_grab_ended.emit()
		return

	if state_changed:
		var blk_pose: Dictionary = _grabbable_block.get_world_pose_dict()
		_grab_start_block_pos = blk_pose["position"] as Vector3
		_grab_start_block_quat = (blk_pose["quat"] as Quaternion).normalized()
		_grab_start_block_scale = float(blk_pose["scale"])
		_grab_start_left_pose = Transform3D(left_pose.basis.orthonormalized(), left_pose.origin)
		_grab_start_right_pose = Transform3D(right_pose.basis.orthonormalized(), right_pose.origin)
		_grabbable_block.begin_grab(cur_count)
		if cur_count > prev_count:
			if _grab_left_active:
				_pulse_haptic(left_controller, 0.30, 0.045)
			if _grab_right_active:
				_pulse_haptic(right_controller, 0.30, 0.045)
		if prev_count == 0:
			block_grab_started.emit(cur_count)

	var home_s: float = _grabbable_block.get_grab_home_scale()
	if cur_count == 2:
		var res2: Dictionary = SkinLayerBlock.compute_two_hand_grab(
			_grab_start_left_pose.origin,
			_grab_start_left_pose.basis.get_rotation_quaternion(),
			_grab_start_right_pose.origin,
			_grab_start_right_pose.basis.get_rotation_quaternion(),
			left_pose.origin,
			left_pose.basis.orthonormalized().get_rotation_quaternion(),
			right_pose.origin,
			right_pose.basis.orthonormalized().get_rotation_quaternion(),
			_grab_start_block_pos,
			_grab_start_block_quat,
			_grab_start_block_scale,
			home_s
		)
		_grabbable_block.update_grab_transform(res2["position"] as Vector3, res2["quat"] as Quaternion, float(res2["scale"]))
	elif _grab_left_active:
		var res_l: Dictionary = SkinLayerBlock.compute_one_hand_grab(
			_grab_start_left_pose.origin,
			_grab_start_left_pose.basis.get_rotation_quaternion(),
			left_pose.origin,
			left_pose.basis.orthonormalized().get_rotation_quaternion(),
			_grab_start_block_pos,
			_grab_start_block_quat,
			_grab_start_block_scale
		)
		_grabbable_block.update_grab_transform(res_l["position"] as Vector3, res_l["quat"] as Quaternion, float(res_l["scale"]))
	elif _grab_right_active:
		var res_r: Dictionary = SkinLayerBlock.compute_one_hand_grab(
			_grab_start_right_pose.origin,
			_grab_start_right_pose.basis.get_rotation_quaternion(),
			right_pose.origin,
			right_pose.basis.orthonormalized().get_rotation_quaternion(),
			_grab_start_block_pos,
			_grab_start_block_quat,
			_grab_start_block_scale
		)
		_grabbable_block.update_grab_transform(res_r["position"] as Vector3, res_r["quat"] as Quaternion, float(res_r["scale"]))


func _desktop_ray_hits_block() -> bool:
	if _grabbable_block == null or not _grabbable_block.is_visible_in_tree() or xr_camera == null:
		return false
	var vp: Viewport = get_viewport()
	if vp == null or vp.gui_get_hovered_control() != null:
		return false
	var screen_pos: Vector2 = (vp.get_visible_rect().size * 0.5) if Input.mouse_mode == Input.MOUSE_MODE_CAPTURED else vp.get_mouse_position()
	var origin: Vector3 = xr_camera.project_ray_origin(screen_pos)
	var dir: Vector3 = xr_camera.project_ray_normal(screen_pos)
	var hit: Dictionary = _grabbable_block.ray_intersects_block(origin, dir, 0.05)
	return bool(hit.get("hit", false))


func _update_desktop_block_hover() -> void:
	if _grabbable_block == null or not _grabbable_block.is_visible_in_tree():
		_desktop_hovering_block = false
		return
	if _desktop_grab_active:
		_grabbable_block.set_grab_proximity(true, 0.0)
		return
	_desktop_hovering_block = _desktop_ray_hits_block()
	var show_hint_halo: bool = _desktop_hovering_block and Input.is_key_pressed(KEY_SHIFT)
	if show_hint_halo:
		_desktop_hint_halo_active = true
		_grabbable_block.set_grab_proximity(true, 0.14)
	elif _desktop_hint_halo_active:
		_desktop_hint_halo_active = false
		_grabbable_block.set_grab_proximity(false, SkinLayerBlock.GRAB_RADIUS_M)


func _try_begin_desktop_grab(move_mode: bool) -> bool:
	if not _desktop_ray_hits_block():
		return false
	_desktop_grab_active = true
	_desktop_grab_move = move_mode
	var bp: Dictionary = _grabbable_block.get_world_pose_dict()
	_desktop_grab_pos = bp["position"] as Vector3
	_desktop_grab_quat = (bp["quat"] as Quaternion).normalized()
	_desktop_grab_scale = float(bp["scale"])
	_grabbable_block.begin_grab(1)
	block_grab_started.emit(1)
	return true


func _update_desktop_grab(relative_px: Vector2, move_mode: bool) -> void:
	if _grabbable_block == null or xr_camera == null:
		return
	var cam_right: Vector3 = xr_camera.global_transform.basis.x.normalized()
	var cam_up: Vector3 = xr_camera.global_transform.basis.y.normalized()
	if move_mode:
		var dist: float = maxf(xr_camera.global_position.distance_to(_grabbable_block.get_grab_target_world_center()), 0.8)
		var pan_scale: float = dist * 0.0014
		_desktop_grab_pos += cam_right * (relative_px.x * pan_scale) - cam_up * (relative_px.y * pan_scale)
		_grabbable_block.update_grab_transform(_desktop_grab_pos, _desktop_grab_quat, _desktop_grab_scale)
		return

	# Pivot free 360-degree trackball rotation around grab target visual center.
	var center_before: Vector3 = _grabbable_block.get_grab_target_world_center()
	var yaw_q := Quaternion(cam_up, -relative_px.x * 0.009)
	var pitch_q := Quaternion(cam_right, -relative_px.y * 0.009)
	var dq: Quaternion = (yaw_q * pitch_q).normalized()
	_desktop_grab_quat = (dq * _desktop_grab_quat).normalized()
	_desktop_grab_pos = center_before + dq * (_desktop_grab_pos - center_before)
	_grabbable_block.update_grab_transform(_desktop_grab_pos, _desktop_grab_quat, _desktop_grab_scale)


func _end_desktop_grab() -> void:
	if not _desktop_grab_active:
		return
	_desktop_grab_active = false
	_desktop_grab_move = false
	if _grabbable_block != null:
		_grabbable_block.end_grab(true)
	block_grab_ended.emit()


func _try_desktop_wheel_scale(factor: float) -> bool:
	if _grabbable_block == null or not _grabbable_block.is_visible_in_tree():
		return false
	if not _desktop_grab_active and not _desktop_ray_hits_block():
		return false
	_grabbable_block.cancel_return()
	var home_s: float = _grabbable_block.get_grab_home_scale()
	var bp: Dictionary = _grabbable_block.get_world_pose_dict()
	var cur_s: float = float(bp["scale"])
	var next_s: float = clampf(cur_s * factor, SkinLayerBlock.MIN_GRAB_SCALE * home_s, SkinLayerBlock.MAX_GRAB_SCALE * home_s)
	var ratio: float = next_s / maxf(cur_s, 0.001)
	var center: Vector3 = _grabbable_block.get_grab_target_world_center()
	var cur_p: Vector3 = bp["position"] as Vector3
	var cur_q: Quaternion = (bp["quat"] as Quaternion).normalized()
	var next_p: Vector3 = center + (cur_p - center) * ratio
	_grabbable_block.update_grab_transform(next_p, cur_q, next_s)
	if _desktop_grab_active:
		_desktop_grab_pos = next_p
		_desktop_grab_scale = next_s
	return true


func get_hand_visual(is_left: bool) -> VRHandVisual:
	return left_hand_visual if is_left else right_hand_visual


func is_bare_hand_tracking_supported() -> bool:
	return _bare_hand_tracking_supported


func is_bare_hand_active(is_left: bool) -> bool:
	return _left_bare_hand_active if is_left else _right_bare_hand_active


func set_hand_tracking_enabled(enabled: bool) -> void:
	_bare_hand_tracking_enabled = enabled
	if not enabled:
		_set_bare_hand_visible(true, false)
		_set_bare_hand_visible(false, false)
		if is_vr_active:
			if left_hand_visual != null:
				left_hand_visual.visible = true
			if right_hand_visual != null:
				right_hand_visual.visible = true


func _setup_optional_bare_hand_tracking() -> void:
	_bare_hand_tracking_supported = (
		ClassDB.class_exists("OpenXRFbHandTrackingMesh")
		and ClassDB.class_exists("XRHandTracker")
	)
	if not _bare_hand_tracking_supported:
		return
	var mesh_ext_on: bool = bool(ProjectSettings.get_setting("xr/openxr/extensions/meta/hand_tracking_mesh", false))
	if not mesh_ext_on:
		return
	if _left_bare_hand_mesh != null or _right_bare_hand_mesh != null:
		return

	var bare_mat := StandardMaterial3D.new()
	bare_mat.albedo_color = Color(0.18, 0.36, 0.54, 0.88)
	bare_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bare_mat.roughness = 0.28
	bare_mat.metallic = 0.14
	bare_mat.emission_enabled = true
	bare_mat.emission = Color(0.12, 0.56, 0.82, 1.0)
	bare_mat.emission_energy_multiplier = 0.35

	_left_bare_hand_mesh = _create_bare_hand_node(true, bare_mat)
	_right_bare_hand_mesh = _create_bare_hand_node(false, bare_mat)


func _create_bare_hand_node(is_left: bool, mat: StandardMaterial3D) -> Node3D:
	var tracker_name: StringName = HAND_TRACKER_LEFT if is_left else HAND_TRACKER_RIGHT
	var tracker_node := XRNode3D.new()
	tracker_node.name = "LeftBareHandTracker" if is_left else "RightBareHandTracker"
	tracker_node.tracker = tracker_name
	tracker_node.pose = &"default"
	tracker_node.show_when_tracked = false
	tracker_node.visible = false
	add_child(tracker_node)

	var inst: Object = ClassDB.instantiate("OpenXRFbHandTrackingMesh")
	if not (inst is Node3D):
		tracker_node.queue_free()
		return null
	var mesh_node := inst as Node3D
	mesh_node.name = "LeftBareHandMesh" if is_left else "RightBareHandMesh"
	mesh_node.set("hand", 0 if is_left else 1)
	mesh_node.set("material", mat)
	tracker_node.add_child(mesh_node)

	if ClassDB.class_exists("XRHandModifier3D"):
		var mod_obj: Object = ClassDB.instantiate("XRHandModifier3D")
		if mod_obj is Node:
			var mod_node := mod_obj as Node
			mod_node.name = "HandModifier"
			mod_node.set("hand_tracker", tracker_name)
			mesh_node.add_child(mod_node)

	return tracker_node


func _set_bare_hand_visible(is_left: bool, show_bare: bool) -> void:
	var mesh_node: Node3D = _left_bare_hand_mesh if is_left else _right_bare_hand_mesh
	if mesh_node != null:
		mesh_node.visible = show_bare
	var prev: bool = _left_bare_hand_active if is_left else _right_bare_hand_active
	if is_left:
		_left_bare_hand_active = show_bare
	else:
		_right_bare_hand_active = show_bare
	if prev != show_bare:
		hand_tracking_state_changed.emit(is_left, show_bare)


func _query_tracker_bare_hand(tracker_name: StringName) -> bool:
	if not _bare_hand_tracking_supported or not _bare_hand_tracking_enabled:
		return false
	var tracker: Variant = XRServer.get_tracker(tracker_name)
	if tracker == null or not (tracker is Object):
		return false
	var tobj := tracker as Object
	if not tobj.is_class("XRHandTracker"):
		return false
	var has_data: bool = bool(tobj.get("has_tracking_data"))
	var src: int = int(tobj.get("hand_tracking_source"))
	return has_data and src == BARE_HAND_TRACKING_SOURCE_UNOBSTRUCTED


func _update_hand_visuals() -> void:
	var left_bare: bool = _query_tracker_bare_hand(HAND_TRACKER_LEFT)
	var right_bare: bool = _query_tracker_bare_hand(HAND_TRACKER_RIGHT)
	_set_bare_hand_visible(true, left_bare and _left_bare_hand_mesh != null)
	_set_bare_hand_visible(false, right_bare and _right_bare_hand_mesh != null)

	if left_hand_visual != null:
		left_hand_visual.visible = not _left_bare_hand_active
		if left_hand_visual.visible:
			var lt: float = left_controller.get_float("trigger")
			var lg: float = left_controller.get_float("grip")
			var ltouch: float = 1.0 if left_controller.is_button_pressed("primary_touch") else 0.0
			left_hand_visual.set_input_values(lt, lg, ltouch)

	if right_hand_visual != null:
		right_hand_visual.visible = not _right_bare_hand_active
		if right_hand_visual.visible:
			var rt: float = right_controller.get_float("trigger")
			var rg: float = right_controller.get_float("grip")
			var rtouch: float = 1.0 if right_controller.is_button_pressed("primary_touch") else 0.0
			right_hand_visual.set_input_values(rt, rg, rtouch)


func pulse_controller_haptic(amplitude: float, duration_sec: float) -> void:
	_pulse_haptic(right_controller, amplitude, duration_sec)


func _pulse_haptic(controller: XRController3D, amplitude: float, duration_sec: float) -> void:
	if controller != null and is_vr_active:
		controller.trigger_haptic_pulse("haptic", 0.0, amplitude, duration_sec, 0.0)
