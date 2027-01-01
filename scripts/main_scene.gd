class_name MainScene
extends Node3D

const SCROLL_REF_SCENE03: String = "res://assests/textures/pdf_refs/scene03_sanskrit_scroll.png"
const LAYER_NAMES_NUMBERED: PackedStringArray = [
	"1.Avabhasini",
	"2.Lohita",
	"3.Shweta",
	"4.Tamra",
	"5.Vedini",
	"6.Rohini",
	"7.Mamsadhara",
]

@export var min_body_distance: float = 0.78

@onready var lab_environment: LabEnvironment = $LabEnvironment
@onready var chapter_director: ChapterDirector = $ChapterDirector
@onready var audio_director: AudioDirector = $AudioDirector
@onready var floating_body: FloatingBody = $FloatingBody
@onready var body_labels: BodyLabels = $BodyLabels
@onready var skin_layer_block: SkinLayerBlock = $ChamberStationRoot/SkinLayerBlock
@onready var vrihi_display: VrihiDisplay = $ChamberStationRoot/VrihiDisplay
@onready var kshira_santana: KshiraSantanaProp = $ChamberStationRoot/KshiraSantanaProp
@onready var shloka_panel: ShlokaScrollPanel = $ShlokaScrollPanel
@onready var disease_gallery: DiseaseGalleryPanel = $DiseaseGalleryPanel
@onready var summary_table: SummaryTablePanel = $SummaryTablePanel
@onready var station_board: StationTextBoard = $StationTextBoard
@onready var chapter_controls: ChapterControls = $ChapterControls
@onready var subtitle_bar_3d: SubtitleBar3D = $SubtitleBar3D
@onready var vr_rig: VRRig = $VRRig
@onready var lighting_root: Node3D = $Lighting
@onready var body_key_light: SpotLight3D = $Lighting/BodyKeyLight
@onready var body_fill_light: SpotLight3D = $Lighting/BodyFillLight
@onready var body_rim_light: SpotLight3D = $Lighting/BodyRimLight
@onready var chamber_bottom_light: OmniLight3D = $ChamberLights/BottomRingLight
@onready var hint_label: Label = $HUD/HintLabel
@onready var subtitle_toast: PanelContainer = $HUD/SubtitleToast
@onready var subtitle_speaker_lbl: Label = $HUD/SubtitleToast/Margin/VBox/SpeakerLabel
@onready var subtitle_text_lbl: Label = $HUD/SubtitleToast/Margin/VBox/TextLabel
@onready var desktop_info_card: DesktopInfoCard = $HUD/InfoCard

const LIGHT_LERP_SPEED: float = 6.5

var _zone_center := Vector2.ZERO
var _current_scene_index: int = 0
var _current_chapter: ChapterData = null
var _light_target: Vector3 = Vector3(0.0, 1.35, 0.0)
var _light_aim_cur: Vector3 = Vector3(0.0, 1.35, 0.0)
var _target_bottom_col: Color = Color(0.24, 0.84, 1.0, 1.0)
var _target_rim_col: Color = Color(0.35, 0.78, 1.0, 1.0)
var _target_bottom_energy: float = 0.72
var _target_key_col: Color = Color(1.0, 0.96, 0.91, 1.0)
var _target_key_energy: float = 3.9
var _target_fill_col: Color = Color(0.68, 0.86, 1.0, 1.0)
var _target_fill_energy: float = 1.25
var _lights_initialized: bool = false
var _body_home_pos: Vector3 = Vector3.ZERO
var _subtitle_hide_timer: float = 0.0
var _subtitle_speaker: String = ""
var _subtitle_text: String = ""
var _ui_font_reg: FontVariation = null
var _ui_font_bold: FontVariation = null
var _cli_forced_near: bool = false
var _initializing_cli_near: bool = false


func _ready() -> void:
	_zone_center = Vector2(floating_body.global_position.x, floating_body.global_position.z)
	_body_home_pos = floating_body.position
	_ui_font_reg = ShlokaScrollPanel.build_ui_font(false)
	_ui_font_bold = ShlokaScrollPanel.build_ui_font(true)
	_apply_hud_fonts()

	_configure_rig()
	_configure_labels()
	_configure_directors()
	_configure_components()

	var initial_index: int = _resolve_initial_chapter_index()
	_initializing_cli_near = _cli_forced_near
	if initial_index >= 0:
		chapter_director.select_chapter(initial_index, true)
	else:
		chapter_director.select_chapter(0, true)
	_initializing_cli_near = false

	if _cli_forced_near:
		vr_rig.global_position = Vector3(0.0, 0.0, 2.32 if (initial_index == 0) else 2.95)
		if _current_chapter != null and _current_chapter.station_type == "body_hub":
			floating_body.set_player_head_position(vr_rig.get_head_position())
			body_labels.set_reveal_immediate(true)
		elif _current_chapter != null and _current_chapter.station_type == "scroll_layers":
			skin_layer_block.set_explode(0.88, false)
			shloka_panel.set_open(true, true)
		elif _current_chapter != null and _current_chapter.station_type == "intro_milk":
			shloka_panel.set_open(true, true)
		elif _current_chapter != null and _current_chapter.station_type == "vrihi_intro":
			vrihi_display.snap_reveal_complete()
		elif _current_chapter != null and _current_chapter.station_type == "layer_focus":
			var target_explode: float = _current_chapter.default_explode if _current_chapter.default_explode > 0.05 else 0.55
			skin_layer_block.set_explode(target_explode, false)
			var f_idx: int = _current_chapter.focus_layer_index
			if f_idx in SkinLayerBlock.FORCEPS_LAYER_INDICES:
				skin_layer_block.play_peel_animation(f_idx, true)
			vrihi_display.snap_reveal_complete()
			shloka_panel.set_open(true, true)
		elif _current_chapter != null and _current_chapter.station_type == "summary":
			skin_layer_block.set_explode(0.0, false)
			skin_layer_block.jump_summary_step(0)

	_update_dynamic_tracking()
	_on_vr_mode_changed(vr_rig.is_vr_active)


func _exit_tree() -> void:
	if audio_director != null:
		audio_director.stop_all()


func _apply_hud_fonts() -> void:
	if _ui_font_bold != null and subtitle_speaker_lbl != null:
		subtitle_speaker_lbl.add_theme_font_override("font", _ui_font_bold)
	if _ui_font_reg != null and subtitle_text_lbl != null:
		subtitle_text_lbl.add_theme_font_override("font", _ui_font_reg)


func _resolve_initial_chapter_index() -> int:
	var arg_val: String = ""
	for arg: String in OS.get_cmdline_user_args():
		if arg.begins_with("--chapter="):
			arg_val = arg.trim_prefix("--chapter=").strip_edges()
		elif arg == "--near":
			_cli_forced_near = true
	if arg_val.is_empty():
		for arg: String in OS.get_cmdline_args():
			if arg.begins_with("--chapter="):
				arg_val = arg.trim_prefix("--chapter=").strip_edges()
			elif arg == "--near":
				_cli_forced_near = true
	if arg_val.is_empty():
		arg_val = OS.get_environment("TWACHA_CHAPTER").strip_edges()
	if not _cli_forced_near and OS.get_environment("TWACHA_NEAR").strip_edges() == "1":
		_cli_forced_near = true
	if arg_val.is_empty():
		return 0

	if arg_val.is_valid_int():
		var num: int = int(arg_val)
		if num >= 1 and num <= chapter_director.get_chapter_count():
			var idx: int = num - 1
			return idx if chapter_director.is_chapter_available(idx) else 0
	for i: int in chapter_director.get_chapter_count():
		var ch: ChapterData = chapter_director.get_chapter(i)
		if ch != null and (ch.id == arg_val or ch.id.begins_with(arg_val)):
			return i if chapter_director.is_chapter_available(i) else 0
	return 0


func _unhandled_input(event: InputEvent) -> void:
	# Allow chapter stepping hotkeys even on Scene 01 where ChapterControls is hidden.
	if chapter_controls != null and chapter_controls.visible:
		return
	if vr_rig != null and vr_rig.is_vr_active:
		return
	if event is InputEventKey:
		var ke := event as InputEventKey
		if not ke.pressed or ke.echo or ke.ctrl_pressed or ke.alt_pressed or ke.meta_pressed:
			return
		match ke.keycode:
			KEY_N:
				chapter_director.next_chapter()
			KEY_P:
				chapter_director.prev_chapter()
			KEY_H:
				chapter_director.go_hub()
			KEY_M:
				var next_mute: bool = not audio_director.is_muted()
				chapter_director.set_muted(next_mute)
				chapter_controls.set_muted(next_mute, false)
			KEY_SPACE:
				audio_director.replay_current()


func _process(delta: float) -> void:
	_update_dynamic_tracking(delta)
	_update_smooth_lights(delta)
	if hint_label != null and not vr_rig.is_vr_active:
		hint_label.visible = Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if _subtitle_hide_timer > 0.0:
		_subtitle_hide_timer = maxf(0.0, _subtitle_hide_timer - delta)
		if _subtitle_hide_timer == 0.0 and not audio_director.is_playing_voice():
			_set_subtitle_display("", "")


func _update_smooth_lights(delta: float) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	var lw: float = 1.0 - exp(-LIGHT_LERP_SPEED * dt)
	if chamber_bottom_light != null:
		if not chamber_bottom_light.light_color.is_equal_approx(_target_bottom_col):
			chamber_bottom_light.light_color = chamber_bottom_light.light_color.lerp(_target_bottom_col, lw)
		if absf(chamber_bottom_light.light_energy - _target_bottom_energy) > 0.005:
			chamber_bottom_light.light_energy = lerpf(chamber_bottom_light.light_energy, _target_bottom_energy, lw)
	if body_rim_light != null:
		if not body_rim_light.light_color.is_equal_approx(_target_rim_col):
			body_rim_light.light_color = body_rim_light.light_color.lerp(_target_rim_col, lw)
	if body_key_light != null:
		if not body_key_light.light_color.is_equal_approx(_target_key_col):
			body_key_light.light_color = body_key_light.light_color.lerp(_target_key_col, lw)
		if absf(body_key_light.light_energy - _target_key_energy) > 0.005:
			body_key_light.light_energy = lerpf(body_key_light.light_energy, _target_key_energy, lw)
	if body_fill_light != null:
		if not body_fill_light.light_color.is_equal_approx(_target_fill_col):
			body_fill_light.light_color = body_fill_light.light_color.lerp(_target_fill_col, lw)
		if absf(body_fill_light.light_energy - _target_fill_energy) > 0.005:
			body_fill_light.light_energy = lerpf(body_fill_light.light_energy, _target_fill_energy, lw)


func _update_dynamic_tracking(delta: float = 0.016) -> void:
	if vr_rig == null:
		return
	var head_pos: Vector3 = vr_rig.get_head_position()
	if lab_environment != null:
		lab_environment.set_player_position(head_pos)

	var st: String = _current_chapter.station_type if _current_chapter != null else "body_hub"
	if floating_body != null and floating_body.visible:
		floating_body.set_player_head_position(head_pos)
		if st == "body_hub":
			if lighting_root != null:
				lighting_root.rotation = Vector3(0.0, floating_body.get_facing_yaw(), 0.0)
			_light_target = floating_body.get_visual_center()
			if body_labels != null and body_labels.visible:
				body_labels.set_tracking_context(
					head_pos,
					floating_body.get_head_top_y(),
					floating_body.get_current_scale(),
					floating_body.get_facing_yaw()
				)
	elif lighting_root != null:
		lighting_root.rotation = Vector3.ZERO

	if skin_layer_block != null and skin_layer_block.visible:
		skin_layer_block.set_player_head_position(head_pos)

	if disease_gallery != null and disease_gallery.visible and disease_gallery.is_zoomed():
		disease_gallery.face_zoom_toward(head_pos)

	if subtitle_bar_3d != null and subtitle_bar_3d.visible and vr_rig != null:
		var yaw: float = floating_body.get_facing_yaw() if (floating_body != null and floating_body.visible and st == "body_hub") else 0.0
		var sub_anchor := Vector3(0.0, 0.76, 1.24) if st == "body_hub" else Vector3(0.0, 0.78, 1.18)
		var rotated_xz := Vector3(sub_anchor.x, 0.0, sub_anchor.z).rotated(Vector3.UP, yaw)
		subtitle_bar_3d.position = Vector3(rotated_xz.x, sub_anchor.y, rotated_xz.z)
		subtitle_bar_3d.rotation = Vector3(-deg_to_rad(14.0), yaw, 0.0)

	_aim_chamber_lights(_light_target, delta)


func _configure_rig() -> void:
	if lab_environment != null:
		vr_rig.configure_room_bounds(
			lab_environment.get_room_bounds(),
			lab_environment.get_obstacle_rects(),
			_zone_center,
			min_body_distance
		)
	ChapterDirector.connect_listener_once(vr_rig.vr_mode_changed, _on_vr_mode_changed)
	ChapterDirector.connect_listener_once(vr_rig.label_hover_changed, _on_rig_label_hover_changed)
	ChapterDirector.connect_listener_once(vr_rig.label_selected, _on_rig_label_selected)
	ChapterDirector.connect_listener_once(vr_rig.ui_collider_hovered, _on_rig_ui_hovered)
	ChapterDirector.connect_listener_once(vr_rig.ui_collider_clicked, _on_rig_ui_clicked)
	ChapterDirector.connect_listener_once(vr_rig.info_panel_toggled, _on_info_panel_toggled)
	ChapterDirector.connect_listener_once(vr_rig.shortcut_action_requested, _on_rig_shortcut_action)


func _configure_labels() -> void:
	if body_labels == null:
		return
	body_labels.set_selected_index(_current_scene_index)
	ChapterDirector.connect_listener_once(body_labels.chapter_selected, _on_chapter_selected)
	if floating_body != null:
		ChapterDirector.connect_listener_once(floating_body.settled_near, _on_body_settled_near)
		ChapterDirector.connect_listener_once(floating_body.leaving_near, _on_body_leaving_near)
		ChapterDirector.connect_listener_once(floating_body.narration_entered, _on_body_narration_entered)
		ChapterDirector.connect_listener_once(floating_body.narration_exited, _on_body_narration_exited)
		ChapterDirector.connect_listener_once(floating_body.energy_pulse_changed, _on_chamber_pulse)


func _configure_directors() -> void:
	audio_director.connect_to_chapter_director(chapter_director)
	if vr_rig != null:
		vr_rig.bind_audio_director(audio_director)
	if desktop_info_card != null:
		desktop_info_card.bind_audio_director(audio_director)
	ChapterDirector.connect_listener_once(chapter_director.chapter_changed, _on_chapter_changed)
	ChapterDirector.connect_listener_once(chapter_director.visited_updated, _on_visited_updated)
	ChapterDirector.connect_listener_once(chapter_director.mute_changed, _on_mute_changed)
	ChapterDirector.connect_listener_once(audio_director.subtitle_changed, _on_subtitle_changed)


func _configure_components() -> void:
	if skin_layer_block != null:
		ChapterDirector.connect_listener_once(skin_layer_block.layer_picked, _on_skin_layer_picked)
		ChapterDirector.connect_listener_once(skin_layer_block.interaction_event, _on_skin_interaction_event)
		ChapterDirector.connect_listener_once(skin_layer_block.summary_layer_lit, _on_skin_summary_layer_lit)
		if vr_rig != null:
			vr_rig.set_grabbable_block(skin_layer_block)
	if summary_table != null:
		ChapterDirector.connect_listener_once(summary_table.layer_selected, _on_summary_layer_selected)
		ChapterDirector.connect_listener_once(summary_table.row_hover_changed, _on_summary_row_hover_changed)
		ChapterDirector.connect_listener_once(summary_table.haptic_requested, _on_ui_haptic)
	if vrihi_display != null:
		ChapterDirector.connect_listener_once(vrihi_display.vrihi_sliced, _on_vrihi_sliced)
	if disease_gallery != null:
		ChapterDirector.connect_listener_once(disease_gallery.photo_zoomed, _on_disease_photo_zoomed)
		ChapterDirector.connect_listener_once(disease_gallery.haptic_requested, _on_ui_haptic)
	if chapter_controls != null:
		ChapterDirector.connect_listener_once(chapter_controls.prev_pressed, func() -> void: chapter_director.prev_chapter())
		ChapterDirector.connect_listener_once(chapter_controls.next_pressed, func() -> void: chapter_director.next_chapter())
		ChapterDirector.connect_listener_once(chapter_controls.hub_pressed, func() -> void: chapter_director.go_hub())
		ChapterDirector.connect_listener_once(chapter_controls.explode_toggled, _on_controls_explode_toggled)
		ChapterDirector.connect_listener_once(chapter_controls.explode_amount_changed, _on_controls_explode_amount_changed)
		ChapterDirector.connect_listener_once(chapter_controls.rotate_requested, _on_controls_rotate_requested)
		ChapterDirector.connect_listener_once(chapter_controls.reset_pose_pressed, _on_controls_reset_pose_pressed)
		ChapterDirector.connect_listener_once(chapter_controls.replay_audio_pressed, func() -> void: audio_director.replay_current())
		ChapterDirector.connect_listener_once(chapter_controls.mute_toggled, _on_controls_mute_toggled)
		ChapterDirector.connect_listener_once(chapter_controls.haptic_requested, _on_ui_haptic)

	var init_muted: bool = chapter_director.is_muted()
	audio_director.set_muted(init_muted)
	if chapter_controls != null:
		chapter_controls.set_muted(init_muted, false)


func _on_chapter_changed(index: int, chapter: ChapterData) -> void:
	_current_scene_index = index
	_current_chapter = chapter
	chapter_director.reset_event_cooldowns()
	_refresh_visited_dots()
	_apply_scene_info(index, chapter)
	_apply_station_layout(chapter)

	if chapter_controls != null:
		var badge: String = chapter.title.replace("SCENE %d – " % chapter.number, "")
		if SceneCatalog.DEMO_MODE_ENABLED:
			badge = "DEMO  •  " + badge
		var display_total: int = chapter_director.get_available_chapter_count() if SceneCatalog.DEMO_MODE_ENABLED else chapter_director.get_chapter_count()
		chapter_controls.set_chapter_state(index, display_total, badge, chapter_director.get_max_available_index())
		chapter_controls.set_next_button_label("Next Laye" if chapter.number == 5 else "")
		chapter_controls.visible = (chapter.station_type != "body_hub")

	if body_labels != null:
		body_labels.set_selected_index(index)


func _apply_station_layout(chapter: ChapterData) -> void:
	var st: String = chapter.station_type

	# Reset transient props & hitboxes cleanly with zero scene reload.
	shloka_panel.hide_panel(true)
	shloka_panel.set_auto_scroll(false)
	disease_gallery.clear_gallery()
	summary_table.hide_table()
	station_board.clear_board()
	if vr_rig != null:
		vr_rig.cancel_active_grab()
	kshira_santana.visible = false
	skin_layer_block.visible = false
	skin_layer_block.cancel_grab()
	skin_layer_block.stop_summary_sequence()
	skin_layer_block.set_selection_locked(false, -1)
	vrihi_display.visible = false
	vrihi_display.set_auto_rotate(false)

	var is_hub: bool = (st == "body_hub")
	body_labels.visible = is_hub
	body_labels.set_hit_enabled(is_hub)
	if not is_hub:
		body_labels.set_reveal_immediate(false)

	match st:
		"body_hub":
			floating_body.visible = true
			floating_body.position = _body_home_pos
			floating_body.set_narration_near(true)
			_set_chamber_light_palette(Color(0.24, 0.84, 1.0, 1.0), Color(0.35, 0.78, 1.0, 1.0), 0.72, false)
			_light_target = floating_body.get_visual_center()
			if chapter_controls != null:
				chapter_controls.set_explode_amount(0.0, false)

		"intro_milk":
			floating_body.visible = true
			floating_body.position = Vector3(-0.68, 0.0, -0.05)
			floating_body.set_facing_yaw_immediate(deg_to_rad(18.0))
			floating_body.set_narration_near(true)
			_set_chamber_light_palette(Color(0.98, 0.74, 0.30, 1.0), Color(1.0, 0.84, 0.44, 1.0), 0.90, true)
			_light_target = Vector3(0.05, 1.25, 0.0)

			kshira_santana.visible = true
			kshira_santana.position = Vector3(0.66, 1.00, 0.22)
			kshira_santana.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-18.0), 0.0)
			kshira_santana.scale = Vector3.ONE * 0.88
			kshira_santana.set_animate(true)
			kshira_santana.set_cycle_phase(0.30)

			shloka_panel.position = Vector3(0.66, 2.06, -0.14)
			shloka_panel.rotation = Vector3(0.0, deg_to_rad(-14.0), 0.0)
			shloka_panel.scale = Vector3.ONE * 0.78
			shloka_panel.set_shloka(
				chapter.title,
				chapter.shloka_text,
				chapter.citation,
				"Twacha forms during fetal development, like cream layers over boiling milk.",
				false,
				""
			)
			shloka_panel.show_panel(false)
			if chapter_controls != null:
				chapter_controls.set_explode_amount(chapter.default_explode, false)

		"scroll_layers":
			floating_body.visible = false
			_set_chamber_light_palette(Color(0.30, 0.78, 0.94, 1.0), Color(0.98, 0.84, 0.62, 1.0), 0.78, true)
			_light_target = Vector3(-0.78, 1.28, 0.14)

			skin_layer_block.visible = true
			skin_layer_block.set_home_pose(Vector3(-0.84, 0.82, 0.14), Vector3(0.0, deg_to_rad(16.0), 0.0), 0.86, true)
			skin_layer_block.set_tags_visible(true)
			skin_layer_block.set_selection_locked(false, -1)
			skin_layer_block.set_focus_layer(-1, false)
			skin_layer_block.set_explode(0.0, false)
			skin_layer_block.set_explode(chapter.default_explode if chapter.default_explode > 0.05 else 0.88, true)

			shloka_panel.position = Vector3(0.76, 1.84, -0.06)
			shloka_panel.rotation = Vector3(0.0, deg_to_rad(-12.0), 0.0)
			shloka_panel.scale = Vector3.ONE * 0.76
			shloka_panel.set_shloka(
				chapter.title,
				chapter.shloka_text,
				chapter.citation,
				chapter.narration_text,
				true,
				SCROLL_REF_SCENE03
			)
			shloka_panel.show_panel(false)
			shloka_panel.set_scroll_progress(0.0, 0)
			shloka_panel.set_auto_scroll(true, 0.032)

			station_board.position = Vector3(0.76, 1.08, 0.02)
			station_board.rotation = Vector3(0.0, deg_to_rad(-12.0), 0.0)
			station_board.show_layer_strip("SEVEN LAYERS OF TWACHA", LAYER_NAMES_NUMBERED, 1.98, 0.185)
			if chapter_controls != null:
				chapter_controls.set_explode_amount(0.88, false)

		"vrihi_intro":
			floating_body.visible = false
			_set_chamber_light_palette(Color(0.98, 0.78, 0.30, 1.0), Color(1.0, 0.88, 0.62, 1.0), 0.95, true)
			_light_target = Vector3(-0.46, 1.48, 0.14)

			vrihi_display.visible = true
			vrihi_display.position = Vector3(-0.48, 1.56, 0.14)
			vrihi_display.rotation = Vector3.ZERO
			vrihi_display.scale = Vector3.ONE * 1.38
			vrihi_display.set_auto_rotate(true)
			vrihi_display.set_division_config(
				maxi(chapter.vrihi_denominator, 1),
				maxi(chapter.vrihi_numerator, 1),
				maxi(chapter.vrihi_grain_count, 1),
				"1/18 Vrihi • First Layer"
			)
			vrihi_display.animate_slice_reveal(1.15)

			station_board.position = Vector3(0.68, 1.56, 0.06)
			station_board.rotation = Vector3(0.0, deg_to_rad(-14.0), 0.0)
			station_board.show_vrihi_flow_card(
				"VRIHI PRAMANA",
				"Vrihi = Rice Grain",
				"Traditional Unit of Measurement",
				PackedStringArray(["1 Rice Grain", "18 Parts", "First Layer"]),
				"= 1/18 Vrihi",
				PackedStringArray(["Rice grain", "Divides into 18 equal parts", "One part glows."]),
				1.24,
				1.06
			)
			if chapter_controls != null:
				chapter_controls.set_explode_amount(0.0, false)

		"layer_focus":
			floating_body.visible = false
			var focus_idx: int = clampi(chapter.focus_layer_index, 0, 6)
			var palettes: Dictionary = {
				0: [Color(0.24, 0.90, 0.94, 1.0), Color(0.26, 0.94, 0.72, 1.0)], # Avabhasini: luminous cyan-emerald
				1: [Color(0.96, 0.36, 0.32, 1.0), Color(1.00, 0.52, 0.42, 1.0)], # Lohita: crimson-coral
				2: [Color(0.84, 0.90, 0.98, 1.0), Color(0.92, 0.96, 1.00, 1.0)], # Shweta: crisp pearl-ivory
				3: [Color(0.98, 0.54, 0.22, 1.0), Color(1.00, 0.64, 0.30, 1.0)], # Tamra: copper-amber
				4: [Color(0.98, 0.80, 0.28, 1.0), Color(1.00, 0.86, 0.38, 1.0)], # Vedini: neural gold
				5: [Color(0.92, 0.44, 0.54, 1.0), Color(0.42, 0.86, 1.00, 1.0)], # Rohini: vascular rose-cyan
				6: [Color(0.88, 0.56, 0.30, 1.0), Color(0.32, 0.86, 1.00, 1.0)], # Mamsadhara: muscle amber-cyan
			}
			var pal: Array = palettes.get(focus_idx, [Color(0.28, 0.88, 1.0, 1.0), Color(0.35, 0.78, 1.0, 1.0)])
			_set_chamber_light_palette(pal[0] as Color, pal[1] as Color, 0.72, true)
			_light_target = Vector3(-0.78, 1.40, 0.24)

			var target_explode: float = chapter.default_explode if chapter.default_explode > 0.05 else 0.55
			skin_layer_block.visible = true
			skin_layer_block.set_home_pose(Vector3(-1.12, 0.94, 0.36), Vector3(0.0, deg_to_rad(14.0), 0.0), 0.92, true)
			skin_layer_block.set_tags_visible(true)
			skin_layer_block.set_selection_locked(true, focus_idx)
			skin_layer_block.set_explode(target_explode, not _initializing_cli_near)
			skin_layer_block.set_focus_layer(focus_idx, not _initializing_cli_near)

			vrihi_display.visible = true
			var denom: int = maxi(chapter.vrihi_denominator, 1)
			var numer: int = maxi(chapter.vrihi_numerator, 1)
			var g_count: int = maxi(chapter.vrihi_grain_count, 1)
			if chapter.number == 10:
				vrihi_display.position = Vector3(-0.04, 1.72, 0.32)
				vrihi_display.scale = Vector3.ONE * 1.00
			elif g_count >= 2:
				vrihi_display.position = Vector3(-0.14, 1.60, 0.32)
				vrihi_display.scale = Vector3.ONE * 1.04
			else:
				vrihi_display.position = Vector3(-0.04, 1.58, 0.32)
				vrihi_display.scale = Vector3.ONE * 1.24
			vrihi_display.rotation = Vector3.ZERO
			vrihi_display.set_auto_rotate(true)
			var vrihi_badge_note: String = "Layer %d" % (focus_idx + 1)
			vrihi_display.set_division_config(denom, numer, g_count, vrihi_badge_note)
			vrihi_display.animate_slice_reveal(0.95)

			if chapter.number == 10 and not chapter.animation_note.strip_edges().is_empty():
				var note_lines := PackedStringArray()
				for raw_line: String in chapter.animation_note.split("\n", false):
					var trimmed: String = raw_line.strip_edges()
					if trimmed != "↓" and not trimmed.is_empty():
						note_lines.append(trimmed)
				if not note_lines.is_empty():
					station_board.position = Vector3(-0.02, 1.13, 0.34)
					station_board.rotation = Vector3.ZERO
					station_board.show_animation_note_card("ANIMATION NOTE", note_lines, 0.66, 0.31)

			if chapter.has_shloka():
				shloka_panel.position = Vector3(1.06, 2.02, 0.24)
				shloka_panel.rotation = Vector3(0.0, deg_to_rad(-14.0), 0.0)
				shloka_panel.scale = Vector3.ONE * 0.76
				shloka_panel.set_shloka(chapter.title, chapter.shloka_text, chapter.citation, chapter.vrihi_note, false, "")
				shloka_panel.show_panel(false)

			if chapter.has_diseases():
				var d_count: int = chapter.get_disease_count()
				var gal_scale: float = 0.80 if d_count <= 2 else (0.74 if d_count <= 4 else 0.67)
				var gal_y: float = 1.22 if d_count <= 2 else (1.24 if d_count <= 4 else 1.18)
				disease_gallery.position = Vector3(1.06, gal_y, 0.34)
				disease_gallery.rotation = Vector3(0.0, deg_to_rad(-14.0), 0.0)
				disease_gallery.scale = Vector3.ONE * gal_scale
				disease_gallery.set_chapter_data(chapter)

			if chapter_controls != null:
				chapter_controls.set_explode_amount(target_explode, false)

		"summary":
			floating_body.visible = false
			_set_chamber_light_palette(Color(0.34, 0.80, 0.96, 1.0), Color(1.0, 0.86, 0.60, 1.0), 0.78, true)
			_light_target = Vector3(-0.88, 1.24, 0.24)
			skin_layer_block.visible = true
			skin_layer_block.set_home_pose(Vector3(-0.98, 0.92, 0.34), Vector3(0.0, deg_to_rad(16.0), 0.0), 0.96, true)
			skin_layer_block.set_tags_visible(true)
			skin_layer_block.set_selection_locked(false, -1)
			skin_layer_block.set_focus_layer(-1, false)
			skin_layer_block.set_explode(0.0, false)
			skin_layer_block.start_summary_sequence(0.95, true)

			summary_table.position = Vector3(0.66, 1.56, 0.24)
			summary_table.rotation = Vector3(0.0, deg_to_rad(-10.0), 0.0)
			summary_table.scale = Vector3.ONE * 0.96
			summary_table.set_rows_from_chapter(chapter)
			summary_table.show_table()
			summary_table.set_active_layer(0)

			if chapter_controls != null:
				chapter_controls.set_explode_amount(0.0, false)


func _set_chamber_light_palette(bottom_col: Color, rim_col: Color, bottom_energy: float, warm_clinical: bool = false) -> void:
	_target_bottom_col = bottom_col
	_target_rim_col = rim_col
	_target_bottom_energy = bottom_energy
	_target_key_col = Color(1.0, 0.94, 0.85, 1.0) if warm_clinical else Color(1.0, 0.96, 0.91, 1.0)
	_target_key_energy = 3.6 if warm_clinical else 3.9
	# Warm clinical inspection fill eliminates cold cyan wash over pink/copper/gold skin layers (keeps <= 7 total lights).
	_target_fill_col = Color(1.0, 0.90, 0.80, 1.0) if warm_clinical else Color(0.68, 0.86, 1.0, 1.0)
	_target_fill_energy = 1.55 if warm_clinical else 1.25

	if not _lights_initialized or _initializing_cli_near:
		_lights_initialized = true
		if chamber_bottom_light != null:
			chamber_bottom_light.light_color = _target_bottom_col
			chamber_bottom_light.light_energy = _target_bottom_energy
		if body_rim_light != null:
			body_rim_light.light_color = _target_rim_col
		if body_key_light != null:
			body_key_light.light_color = _target_key_col
			body_key_light.light_energy = _target_key_energy
		if body_fill_light != null:
			body_fill_light.light_color = _target_fill_col
			body_fill_light.light_energy = _target_fill_energy


func _refresh_visited_dots() -> void:
	if body_labels == null or chapter_director == null:
		return
	var store: ProgressStore = chapter_director.get_progress_store()
	if store != null:
		body_labels.set_visited_chapter_ids(store.visited_chapters)


func _on_visited_updated(_chapter_id: String, _count: int) -> void:
	_refresh_visited_dots()


func _on_chamber_pulse(amount: float) -> void:
	if lab_environment != null:
		lab_environment.set_chamber_pulse(amount)
	if _current_chapter != null and _current_chapter.station_type == "body_hub":
		_target_bottom_energy = 0.70 + amount * 0.65


func _on_body_settled_near() -> void:
	if _current_chapter != null and _current_chapter.station_type == "body_hub":
		body_labels.set_revealed(true)
	if audio_director != null and audio_director.resume_from_distance():
		return
	chapter_director.request_explanation("enter_near")


func _on_body_leaving_near() -> void:
	if _current_chapter != null and _current_chapter.station_type == "body_hub":
		body_labels.set_revealed(false)


func _on_body_narration_entered() -> void:
	if audio_director != null and audio_director.resume_from_distance():
		return


func _on_body_narration_exited() -> void:
	if audio_director != null:
		audio_director.pause_for_distance()


func _on_skin_layer_picked(layer_idx: int) -> void:
	if skin_layer_block == null or not skin_layer_block.is_layer_selectable(layer_idx):
		return
	if _current_chapter != null and _current_chapter.station_type == "summary":
		var target_ch: int = 4 + clampi(layer_idx, 0, 6)
		chapter_director.select_chapter(target_ch)
		return
	if _current_chapter != null and _current_chapter.station_type == "layer_focus":
		# Keep the active Kala focused while locked on Scenes 05-11.
		skin_layer_block.set_focus_layer(layer_idx, true)
		return
	var next_idx: int = -1 if skin_layer_block.get_focus_layer() == layer_idx else layer_idx
	skin_layer_block.set_focus_layer(next_idx, true)


func _on_skin_summary_layer_lit(layer_idx: int) -> void:
	if summary_table != null and summary_table.visible:
		summary_table.set_active_layer(layer_idx)


func _on_summary_layer_selected(layer_idx: int) -> void:
	audio_director.play_sfx("select", 0.03)
	chapter_director.select_chapter(4 + clampi(layer_idx, 0, 6))


func _on_summary_row_hover_changed(row_idx: int) -> void:
	if skin_layer_block != null and skin_layer_block.visible and _current_chapter != null and _current_chapter.station_type == "summary":
		skin_layer_block.set_hovered_layer(row_idx)


func _on_skin_interaction_event(event_id: String, _payload: Dictionary) -> void:
	if event_id == "leave_near":
		if audio_director != null:
			audio_director.pause_for_distance()
		return
	if event_id == "enter_near":
		if audio_director != null and audio_director.resume_from_distance():
			return
	chapter_director.request_explanation(event_id)


func _on_vrihi_sliced(_divisions: int, _glow_count: int, _grain_count: int) -> void:
	chapter_director.request_explanation("vrihi_sliced")


func _on_disease_photo_zoomed(label_text: String) -> void:
	var msg: String = "Enlarging clinical reference photo: %s. Select again to close." % label_text
	chapter_director.request_explanation("photo_zoomed", msg)


func _on_controls_explode_toggled(exploded: bool) -> void:
	if skin_layer_block != null and skin_layer_block.visible:
		skin_layer_block.set_explode(1.0 if exploded else 0.0, true)


func _on_controls_explode_amount_changed(amount: float) -> void:
	if skin_layer_block != null and skin_layer_block.visible:
		skin_layer_block.set_explode(amount, false)


func _on_controls_rotate_requested(dir: float) -> void:
	var delta_yaw: float = dir * deg_to_rad(25.0)
	if skin_layer_block != null and skin_layer_block.visible:
		skin_layer_block.rotate_inspect(delta_yaw)
	elif vrihi_display != null and vrihi_display.visible:
		vrihi_display.rotation.y += delta_yaw
		chapter_director.request_explanation("rotate_inspect")
	elif kshira_santana != null and kshira_santana.visible:
		kshira_santana.rotation.y += delta_yaw
		chapter_director.request_explanation("rotate_inspect")
	elif floating_body != null and floating_body.visible:
		floating_body.set_facing_yaw_immediate(floating_body.get_facing_yaw() + delta_yaw)
		chapter_director.request_explanation("rotate_inspect")


func _on_controls_reset_pose_pressed() -> void:
	if vr_rig != null:
		vr_rig.cancel_active_grab(false)
	if skin_layer_block != null and skin_layer_block.visible:
		skin_layer_block.reset_to_home_pose(true)
	elif vrihi_display != null and vrihi_display.visible:
		vrihi_display.rotation = Vector3.ZERO
	elif kshira_santana != null and kshira_santana.visible:
		kshira_santana.rotation = Vector3(deg_to_rad(14.0), deg_to_rad(-18.0), 0.0)
	elif floating_body != null and floating_body.visible:
		floating_body.set_facing_yaw_immediate(deg_to_rad(18.0))


func _on_controls_mute_toggled(muted: bool) -> void:
	chapter_director.set_muted(muted)
	audio_director.set_muted(muted)


func _on_mute_changed(muted: bool) -> void:
	if chapter_controls != null:
		chapter_controls.set_muted(muted, false)


func _on_ui_haptic(amplitude: float, duration_sec: float) -> void:
	if vr_rig != null:
		vr_rig.pulse_controller_haptic(amplitude, duration_sec)


func _on_rig_label_hover_changed(index: int) -> void:
	if body_labels != null and body_labels.visible:
		body_labels.set_hovered_index(index)
		if index >= 0 and chapter_director.is_chapter_available(index):
			audio_director.play_sfx("hover", 0.04)


func _on_rig_label_selected(index: int) -> void:
	if body_labels != null and body_labels.visible:
		if not chapter_director.is_chapter_available(index):
			return
		audio_director.play_sfx("select", 0.03)
		body_labels.select_chapter(index)


func _on_rig_ui_hovered(col: Object, hit_pos: Vector3) -> void:
	var info_panel: ControllerInfoPanel = vr_rig.get_info_panel() if vr_rig != null else null
	if info_panel != null and info_panel.is_open:
		if info_panel.handle_ray_collider(col, false, hit_pos):
			return
		info_panel.clear_ray_hover()
	if chapter_controls != null and chapter_controls.visible:
		if chapter_controls.handle_ray_collider(col, false, hit_pos):
			return
		chapter_controls.set_hovered_button("")
	if disease_gallery != null and disease_gallery.visible:
		if disease_gallery.handle_ray_collider(col, false):
			return
		disease_gallery.set_hovered_card(-1)
	if summary_table != null and summary_table.visible:
		if summary_table.handle_ray_collider(col, false):
			return
		summary_table.set_hovered_row(-1)
	if skin_layer_block != null and skin_layer_block.visible and col is Area3D:
		var area := col as Area3D
		if area.has_meta("layer_index") and skin_layer_block.is_ancestor_of(area):
			var l_idx: int = int(area.get_meta("layer_index"))
			if skin_layer_block.is_layer_selectable(l_idx):
				skin_layer_block.set_hovered_layer(l_idx)
				return
	if skin_layer_block != null:
		skin_layer_block.set_hovered_layer(-1)


func _on_rig_ui_clicked(col: Object, hit_pos: Vector3) -> void:
	var info_panel: ControllerInfoPanel = vr_rig.get_info_panel() if vr_rig != null else null
	if info_panel != null and info_panel.is_open:
		if info_panel.handle_ray_collider(col, true, hit_pos):
			audio_director.play_sfx("select", 0.03)
			return
	if chapter_controls != null and chapter_controls.visible:
		if chapter_controls.handle_ray_collider(col, true, hit_pos):
			audio_director.play_sfx("select", 0.03)
			return
	if disease_gallery != null and disease_gallery.visible:
		if disease_gallery.handle_ray_collider(col, true):
			return
	if summary_table != null and summary_table.visible:
		if summary_table.handle_ray_collider(col, true):
			return
	if skin_layer_block != null and skin_layer_block.visible and col is Area3D:
		var area := col as Area3D
		if area.has_meta("layer_index") and skin_layer_block.is_ancestor_of(area):
			var l_idx: int = int(area.get_meta("layer_index"))
			if skin_layer_block.is_layer_selectable(l_idx):
				skin_layer_block.pick_layer(l_idx)
				audio_director.play_sfx("select", 0.03)


func _on_chapter_selected(index: int) -> void:
	chapter_director.select_chapter(index)


func _apply_scene_info(_index: int, chapter: ChapterData) -> void:
	var total: int = 12
	if chapter_director != null:
		total = chapter_director.get_available_chapter_count() if SceneCatalog.DEMO_MODE_ENABLED else chapter_director.get_chapter_count()
	if vr_rig != null:
		vr_rig.set_chapter_data(chapter, true, total)
	if desktop_info_card != null:
		desktop_info_card.set_chapter_data(chapter, true, total)


func _on_subtitle_changed(speaker: String, text: String) -> void:
	_set_subtitle_display(speaker, text)
	_subtitle_hide_timer = 5.0 if not text.strip_edges().is_empty() else 0.0


func _set_subtitle_display(speaker: String, text: String) -> void:
	_subtitle_speaker = speaker.strip_edges()
	_subtitle_text = text.strip_edges()

	var is_vr: bool = (vr_rig != null and vr_rig.is_vr_active)
	if subtitle_bar_3d != null:
		if is_vr:
			subtitle_bar_3d.set_subtitle(_subtitle_speaker, _subtitle_text)
		else:
			subtitle_bar_3d.visible = false

	if subtitle_toast != null:
		if is_vr or _subtitle_text.is_empty():
			subtitle_toast.visible = false
		else:
			var compact_text: String = _subtitle_text.replace("\n", " ")
			if compact_text.length() > 110:
				compact_text = compact_text.substr(0, 107) + "..."
			var spk: String = _subtitle_speaker.to_upper() if not _subtitle_speaker.is_empty() else "GUIDE"
			var col: Color = Color(0.98, 0.80, 0.34, 1.0) if spk == "SHLOKA" else Color(0.32, 0.90, 1.0, 1.0)
			if subtitle_speaker_lbl != null:
				subtitle_speaker_lbl.text = spk
				subtitle_speaker_lbl.add_theme_color_override("font_color", col)
			if subtitle_text_lbl != null:
				subtitle_text_lbl.text = compact_text
			subtitle_toast.visible = true


func _on_vr_mode_changed(is_active: bool) -> void:
	if chapter_controls != null:
		chapter_controls.set_vr_mode(is_active)
	if hint_label != null:
		hint_label.visible = not is_active and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED
	if desktop_info_card != null:
		desktop_info_card.set_open((not is_active) and vr_rig.is_info_panel_open(), true)
	_set_subtitle_display(_subtitle_speaker, _subtitle_text)


func _on_rig_shortcut_action(action_id: String) -> void:
	match action_id:
		"prev":
			if _current_scene_index > 0:
				audio_director.play_sfx("select", 0.03)
				chapter_director.prev_chapter()
		"next":
			if chapter_director != null and chapter_director.has_next_chapter():
				audio_director.play_sfx("select", 0.03)
				chapter_director.next_chapter()
		"hub":
			audio_director.play_sfx("select", 0.03)
			chapter_director.go_hub()
		"explode":
			if skin_layer_block != null and skin_layer_block.visible:
				var next_exploded: bool = skin_layer_block.get_explode() < 0.35
				skin_layer_block.set_explode(1.0 if next_exploded else 0.0, true)
				if chapter_controls != null:
					chapter_controls.set_exploded(next_exploded, false)
				audio_director.play_sfx("select", 0.03)
		"reset_pose":
			_on_controls_reset_pose_pressed()
			audio_director.play_sfx("select", 0.03)
		"mute":
			var next_mute: bool = not audio_director.is_muted()
			chapter_director.set_muted(next_mute)
			audio_director.set_muted(next_mute)
			if chapter_controls != null:
				chapter_controls.set_muted(next_mute, false)


func _on_info_panel_toggled(is_open: bool) -> void:
	if desktop_info_card != null and not vr_rig.is_vr_active:
		desktop_info_card.set_open(is_open, false)


func _aim_chamber_lights(target: Vector3, delta: float = 0.016) -> void:
	var dt: float = clampf(delta, 0.0, 0.1)
	if _initializing_cli_near or not _lights_initialized:
		_light_aim_cur = target
	else:
		var aw: float = 1.0 - exp(-LIGHT_LERP_SPEED * dt)
		_light_aim_cur = _light_aim_cur.lerp(target, aw)
	if body_key_light != null and body_key_light.global_position.distance_squared_to(_light_aim_cur) > 0.01:
		body_key_light.look_at(_light_aim_cur, Vector3.UP)
	if body_fill_light != null and body_fill_light.global_position.distance_squared_to(_light_aim_cur) > 0.01:
		body_fill_light.look_at(_light_aim_cur + Vector3(0.0, -0.05, 0.0), Vector3.UP)
	if body_rim_light != null and body_rim_light.global_position.distance_squared_to(_light_aim_cur) > 0.01:
		body_rim_light.look_at(_light_aim_cur + Vector3(0.0, 0.1, 0.0), Vector3.UP)
