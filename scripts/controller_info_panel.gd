class_name ControllerInfoPanel
extends Node3D

signal haptic_requested(amplitude: float, duration_sec: float)
signal visibility_changed_panel(opened: bool)

const UI_LAYER_BIT: int = 16 # Physics layer 5 ("ui")
const VP_SIZE: Vector2i = Vector2i(920, 680)
const WORLD_SIZE: Vector2 = Vector2(0.34, 0.251)

const OPEN_LERP_SPEED: float = 16.0
const CLOSE_LERP_SPEED: float = 18.0

@export var open_by_default: bool = true
@export var render_priority_override: int = 3

@onready var viewport: SubViewport = $ContentViewport
@onready var display_root: Node3D = $DisplayRoot
@onready var frame_backing: MeshInstance3D = $DisplayRoot/FrameBacking
@onready var display_quad: MeshInstance3D = $DisplayRoot/DisplayQuad
@onready var top_rail: MeshInstance3D = $DisplayRoot/TopRail
@onready var bottom_rail: MeshInstance3D = $DisplayRoot/BottomRail
@onready var hit_area: Area3D = $DisplayRoot/HitArea
@onready var hit_shape: CollisionShape3D = $DisplayRoot/HitArea/CollisionShape3D

var is_open: bool = true
var _is_ready: bool = false
var _vp_dirty_frames: int = 0
var _anim_scale: float = 1.0
var _anim_fade: float = 1.0
var _is_animating_open_close: bool = false
var _is_active_scene: bool = true

var _quad_mat: StandardMaterial3D = null
var _rail_mat: StandardMaterial3D = null
var _slate_view: TranscriptSlateView = null
var _pending_chapter: ChapterData = null
var _pending_entry: Dictionary = {}
var _pending_audio_director: AudioDirector = null
var _pending_total_chapters: int = 12


func _ready() -> void:
	_init_3d_frame()
	_build_viewport_ui()
	_is_ready = true

	if _pending_audio_director != null:
		_slate_view.bind_audio_director(_pending_audio_director)
	if _pending_chapter != null:
		_slate_view.set_chapter_data(_pending_chapter, _is_active_scene, _pending_total_chapters)
	elif not _pending_entry.is_empty():
		_slate_view.set_scene_info_dict(_pending_entry, _is_active_scene)

	is_open = open_by_default
	_anim_scale = 1.0 if is_open else 0.08
	_anim_fade = 1.0 if is_open else 0.0
	_apply_open_visuals()
	if is_open:
		mark_dirty(5)
	else:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _process(delta: float) -> void:
	if not _is_ready:
		return

	var dt: float = maxf(delta, 0.0)
	if _is_animating_open_close:
		var target_s: float = 1.0 if is_open else 0.08
		var target_f: float = 1.0 if is_open else 0.12
		var speed: float = OPEN_LERP_SPEED if is_open else CLOSE_LERP_SPEED
		var alpha: float = 1.0 - exp(-speed * dt)
		_anim_scale = lerpf(_anim_scale, target_s, alpha)
		_anim_fade = lerpf(_anim_fade, target_f, alpha)
		if absf(_anim_scale - target_s) < 0.004:
			_anim_scale = target_s
			_anim_fade = target_f
			_is_animating_open_close = false
		_apply_open_visuals()

	if _vp_dirty_frames > 0:
		_vp_dirty_frames -= 1
		if _vp_dirty_frames == 0:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED


func bind_audio_director(director: AudioDirector) -> void:
	_pending_audio_director = director
	if _is_ready and _slate_view != null:
		_slate_view.bind_audio_director(director)
		mark_dirty(4)


func set_chapter_data(chapter: ChapterData, is_active_scene: bool = true, total_chapters: int = 12) -> void:
	_pending_chapter = chapter
	_pending_entry = {}
	_is_active_scene = is_active_scene
	_pending_total_chapters = total_chapters
	if _is_ready and _slate_view != null:
		_slate_view.set_chapter_data(chapter, is_active_scene, total_chapters)
		_update_rail_color(is_active_scene)
		mark_dirty(5)


func set_scene_info(entry: Dictionary, is_active_scene: bool) -> void:
	_pending_entry = entry.duplicate()
	_pending_chapter = null
	_is_active_scene = is_active_scene
	if _is_ready and _slate_view != null:
		_slate_view.set_scene_info_dict(entry, is_active_scene)
		_update_rail_color(is_active_scene)
		mark_dirty(5)


func toggle_open() -> bool:
	set_open(not is_open)
	return is_open


func set_open(open: bool, instant: bool = false) -> void:
	if is_open == open and not instant:
		return
	is_open = open
	if not _is_ready:
		return

	if instant:
		_is_animating_open_close = false
		_anim_scale = 1.0 if is_open else 0.08
		_anim_fade = 1.0 if is_open else 0.12
		_apply_open_visuals()
		if is_open:
			mark_dirty(5)
		else:
			viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		visibility_changed_panel.emit(is_open)
		return

	_is_animating_open_close = true
	if is_open:
		visible = true
		display_root.visible = true
		mark_dirty(5)
	if hit_area != null:
		hit_area.collision_layer = UI_LAYER_BIT if is_open else 0
	visibility_changed_panel.emit(is_open)


func scroll_transcript(delta_px: float, instant: bool = false) -> void:
	if _slate_view == null:
		return
	_slate_view.scroll_by(delta_px, instant)
	mark_dirty(5)


func press_transport_action(action_id: String) -> bool:
	if _slate_view == null:
		return false
	var ok: bool = _slate_view.press_action(action_id)
	if ok:
		haptic_requested.emit(0.22, 0.036)
		mark_dirty(4)
	return ok


func set_seek_ratio(ratio: float) -> float:
	if _slate_view == null:
		return 0.0
	var pos: float = _slate_view.set_seek_ratio(ratio)
	mark_dirty(4)
	return pos


func handle_ray_collider(col: Object, clicked: bool, hit_world_pos: Vector3, dragging: bool = false) -> bool:
	if not is_open or not visible or not (col is Area3D):
		return false
	var area := col as Area3D
	if area != hit_area and not is_ancestor_of(area):
		return false
	if _slate_view == null:
		return false

	var vp_pos: Vector2 = world_to_viewport_pos(hit_world_pos)
	var hit_id: String = _slate_view.handle_vr_pointer(vp_pos, clicked, dragging)
	if clicked and not hit_id.is_empty():
		haptic_requested.emit(0.24, 0.038)
	mark_dirty(4)
	return true


func clear_ray_hover() -> void:
	if _slate_view != null:
		_slate_view.clear_vr_hover()


func world_to_viewport_pos(world_pos: Vector3) -> Vector2:
	var local_pos: Vector3 = display_root.to_local(world_pos)
	var u: float = clampf((local_pos.x / WORLD_SIZE.x) + 0.5, 0.0, 1.0)
	var v: float = clampf(0.5 - (local_pos.y / WORLD_SIZE.y), 0.0, 1.0)
	return Vector2(u * float(VP_SIZE.x), v * float(VP_SIZE.y))


func get_slate_view() -> TranscriptSlateView:
	return _slate_view


func get_hit_area() -> Area3D:
	return hit_area


func mark_dirty(frames: int = 3) -> void:
	if not _is_ready or (not is_open and not _is_animating_open_close):
		return
	_vp_dirty_frames = maxi(_vp_dirty_frames, frames)
	if viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _init_3d_frame() -> void:
	viewport.size = VP_SIZE
	viewport.transparent_bg = false

	var quad := QuadMesh.new()
	quad.size = WORLD_SIZE
	_quad_mat = StandardMaterial3D.new()
	_quad_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	# Strictly opaque to avoid transparency bleed over the blue grid floor on Mobile Vulkan.
	_quad_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_quad_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_OPAQUE_ONLY
	_quad_mat.cull_mode = BaseMaterial3D.CULL_BACK
	_quad_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_quad_mat.render_priority = render_priority_override
	_quad_mat.albedo_texture = viewport.get_texture()
	display_quad.mesh = quad
	display_quad.material_override = _quad_mat
	display_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var back_box := BoxMesh.new()
	back_box.size = Vector3(WORLD_SIZE.x + 0.012, WORLD_SIZE.y + 0.012, 0.008)
	var back_mat := StandardMaterial3D.new()
	back_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	back_mat.albedo_color = Color(0.012, 0.030, 0.072, 1.0)
	frame_backing.mesh = back_box
	frame_backing.material_override = back_mat
	frame_backing.position = Vector3(0.0, 0.0, -0.005)
	frame_backing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var rail_box := BoxMesh.new()
	rail_box.size = Vector3(WORLD_SIZE.x + 0.008, 0.0035, 0.009)
	_rail_mat = StandardMaterial3D.new()
	_rail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rail_mat.albedo_color = TranscriptSlateView.COLOR_CYAN
	top_rail.mesh = rail_box
	top_rail.material_override = _rail_mat
	top_rail.position = Vector3(0.0, WORLD_SIZE.y * 0.5 + 0.0022, -0.001)
	top_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bottom_rail.mesh = rail_box
	bottom_rail.material_override = _rail_mat
	bottom_rail.position = Vector3(0.0, -WORLD_SIZE.y * 0.5 - 0.0022, -0.001)
	bottom_rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	hit_area.collision_layer = UI_LAYER_BIT
	hit_area.collision_mask = 0
	hit_area.set_meta("ui_role", "controller_info_panel")
	var box := BoxShape3D.new()
	box.size = Vector3(WORLD_SIZE.x, WORLD_SIZE.y, 0.016)
	hit_shape.shape = box
	hit_area.position = Vector3(0.0, 0.0, 0.004)


func _build_viewport_ui() -> void:
	var bg_panel := PanelContainer.new()
	bg_panel.name = "UIRoot"
	bg_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var bg := StyleBoxFlat.new()
	bg.bg_color = TranscriptSlateView.COLOR_BG_BASE
	bg.border_width_left = 3
	bg.border_width_top = 4
	bg.border_width_right = 3
	bg.border_width_bottom = 4
	bg.border_color = TranscriptSlateView.COLOR_GOLD
	bg.content_margin_left = 22
	bg.content_margin_right = 22
	bg.content_margin_top = 18
	bg.content_margin_bottom = 16
	bg_panel.add_theme_stylebox_override("panel", bg)
	viewport.add_child(bg_panel)

	_slate_view = TranscriptSlateView.new()
	_slate_view.name = "TranscriptSlateView"
	_slate_view.setup(false, func() -> void: mark_dirty(3))
	_slate_view.action_triggered.connect(func(_id: String) -> void:
		haptic_requested.emit(0.20, 0.032)
		mark_dirty(4)
	)
	_slate_view.seek_requested.connect(func(_p: float) -> void: mark_dirty(3))
	bg_panel.add_child(_slate_view)


func _update_rail_color(is_active_scene: bool) -> void:
	if _rail_mat != null:
		_rail_mat.albedo_color = TranscriptSlateView.COLOR_CYAN if is_active_scene else TranscriptSlateView.COLOR_GOLD


func _apply_open_visuals() -> void:
	var show_node: bool = is_open or _is_animating_open_close or _anim_scale > 0.095
	visible = show_node
	if display_root != null:
		display_root.visible = show_node
		display_root.scale = Vector3.ONE * _anim_scale
	if _quad_mat != null:
		_quad_mat.albedo_color = Color(_anim_fade, _anim_fade, _anim_fade, 1.0)
	if hit_area != null:
		hit_area.collision_layer = UI_LAYER_BIT if is_open else 0
	if not is_open and not _is_animating_open_close and viewport != null:
		viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
