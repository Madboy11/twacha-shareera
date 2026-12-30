class_name LabEnvironment
extends Node3D

const ROOM_HALF_W: float = 5.0
const ROOM_HALF_D: float = 4.8
const ROOM_HEIGHT: float = 3.8
const CHAMBER_RADIUS: float = 1.22

@export var chamber_beam_height_bottom: float = 1.05
@export var chamber_beam_height_top: float = 1.08

var _floor_mat: ShaderMaterial = null
var _bottom_ring_mat: ShaderMaterial = null
var _top_ring_mat: ShaderMaterial = null
var _bottom_beam_mat: ShaderMaterial = null
var _top_beam_mat: ShaderMaterial = null
var _obstacle_rects: Array[Rect2] = []
var _room_bounds: Rect2 = Rect2(-ROOM_HALF_W, -ROOM_HALF_D, ROOM_HALF_W * 2.0, ROOM_HALF_D * 2.0)

var _mat_wall: StandardMaterial3D = null
var _mat_dado: StandardMaterial3D = null
var _mat_ceiling: StandardMaterial3D = null
var _mat_trim: StandardMaterial3D = null
var _mat_metal_dark: StandardMaterial3D = null
var _mat_cabinet: StandardMaterial3D = null
var _mat_counter: StandardMaterial3D = null
var _mat_led_cyan: StandardMaterial3D = null
var _mat_led_warm: StandardMaterial3D = null
var _mat_glass_prop: StandardMaterial3D = null
var _mat_door: StandardMaterial3D = null
var _mat_shadow_radial: StandardMaterial3D = null
var _mat_shadow_rect: StandardMaterial3D = null
var _ui_font_latin_bold: FontVariation = null


func _ready() -> void:
	_ui_font_latin_bold = ShlokaScrollPanel.build_latin_ui_font(true)
	_init_materials()
	_build_room_shell()
	_build_experiment_chamber()
	_build_wall_cabinets_and_signage()
	_build_tables_and_props()


func get_room_bounds() -> Rect2:
	return _room_bounds


func get_obstacle_rects() -> Array[Rect2]:
	return _obstacle_rects


func set_player_position(head_pos: Vector3) -> void:
	if _floor_mat != null:
		_floor_mat.set_shader_parameter("player_pos", head_pos)


func set_chamber_pulse(amount: float) -> void:
	var c: float = clampf(amount, 0.0, 2.0)
	if _floor_mat != null:
		_floor_mat.set_shader_parameter("chamber_pulse", c)
	if _bottom_ring_mat != null:
		_bottom_ring_mat.set_shader_parameter("pulse_intensity", c)
	if _top_ring_mat != null:
		_top_ring_mat.set_shader_parameter("pulse_intensity", c)
	if _bottom_beam_mat != null:
		_bottom_beam_mat.set_shader_parameter("pulse_intensity", c)
	if _top_beam_mat != null:
		_top_beam_mat.set_shader_parameter("pulse_intensity", c)


func _init_materials() -> void:
	var pbr := "res://assests/textures/lab_pbr/"
	_mat_wall = _make_pbr_std(Color(0.185, 0.228, 0.292, 1.0), 0.78, 0.06, pbr + "wall_panel_albedo.png", pbr + "wall_panel_normal.png", pbr + "wall_panel_rough.png", 0.42, 0.52)
	_mat_dado = _make_pbr_std(Color(0.118, 0.152, 0.205, 1.0), 0.64, 0.16, pbr + "dado_albedo.png", pbr + "dado_normal.png", pbr + "dado_rough.png", 0.58, 0.48)
	_mat_ceiling = _make_pbr_std(Color(0.105, 0.132, 0.175, 1.0), 0.86, 0.05, pbr + "ceiling_albedo.png", pbr + "ceiling_normal.png", pbr + "ceiling_rough.png", 0.44, 0.56)
	_mat_trim = _make_pbr_std(Color(0.50, 0.56, 0.64, 1.0), 0.42, 0.48, pbr + "brushed_steel_albedo.png", pbr + "brushed_steel_normal.png", pbr + "brushed_steel_rough.png", 1.35, 0.36)
	_mat_metal_dark = _make_pbr_std(Color(0.115, 0.145, 0.195, 1.0), 0.58, 0.22, pbr + "brushed_steel_albedo.png", pbr + "brushed_steel_normal.png", pbr + "cabinet_rough.png", 1.25, 0.22)
	_mat_cabinet = _make_pbr_std(Color(0.71, 0.76, 0.82, 1.0), 0.50, 0.06, pbr + "cabinet_albedo.png", pbr + "cabinet_normal.png", pbr + "cabinet_rough.png", 1.05, 0.28)
	_mat_counter = _make_pbr_std(Color(0.145, 0.175, 0.225, 1.0), 0.46, 0.12, pbr + "wall_panel_albedo.png", "", pbr + "cabinet_rough.png", 1.2, 0.0)
	_mat_door = _make_pbr_std(Color(0.20, 0.255, 0.325, 1.0), 0.50, 0.26, pbr + "dado_albedo.png", pbr + "brushed_steel_normal.png", pbr + "brushed_steel_rough.png", 0.75, 0.30)

	_mat_led_cyan = StandardMaterial3D.new()
	_mat_led_cyan.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_led_cyan.albedo_color = Color(0.28, 0.84, 1.0, 1.0)

	_mat_led_warm = StandardMaterial3D.new()
	_mat_led_warm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat_led_warm.albedo_color = Color(0.92, 0.92, 0.88, 1.0)

	_mat_glass_prop = StandardMaterial3D.new()
	_mat_glass_prop.albedo_color = Color(0.58, 0.86, 1.0, 0.42)
	_mat_glass_prop.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat_glass_prop.roughness = 0.08
	_mat_glass_prop.metallic = 0.05
	_mat_glass_prop.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat_glass_prop.emission_enabled = true
	_mat_glass_prop.emission = Color(0.08, 0.30, 0.48, 1.0)
	_mat_glass_prop.emission_energy_multiplier = 0.35

	_mat_shadow_radial = _make_shadow_mat(pbr + "contact_shadow_radial.png", 0.52)
	_mat_shadow_rect = _make_shadow_mat(pbr + "contact_shadow_rect.png", 0.46)


func _make_pbr_std(albedo: Color, rough: float, metal: float, albedo_path: String, normal_path: String, rough_path: String, triplanar_scale: float, normal_scale: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * triplanar_scale
	if not albedo_path.is_empty() and ResourceLoader.exists(albedo_path):
		m.albedo_texture = load(albedo_path) as Texture2D
	if not normal_path.is_empty() and ResourceLoader.exists(normal_path):
		m.normal_enabled = true
		m.normal_texture = load(normal_path) as Texture2D
		m.normal_scale = normal_scale
	if not rough_path.is_empty() and ResourceLoader.exists(rough_path):
		m.roughness_texture = load(rough_path) as Texture2D
		m.roughness = 1.0
	return m


func _make_shadow_mat(tex_path: String, alpha: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.cull_mode = BaseMaterial3D.CULL_BACK
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	m.albedo_color = Color(0.0, 0.0, 0.0, alpha)
	m.render_priority = -8
	if ResourceLoader.exists(tex_path):
		m.albedo_texture = load(tex_path) as Texture2D
	return m


func _add_contact_shadow(parent: Node3D, node_name: String, pos_xz: Vector2, size_xz: Vector2, is_rect: bool, yaw_deg: float = 0.0) -> void:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var pm := PlaneMesh.new()
	pm.size = size_xz
	mi.mesh = pm
	mi.material_override = _mat_shadow_rect if is_rect else _mat_shadow_radial
	mi.position = Vector3(pos_xz.x, 0.004, pos_xz.y)
	mi.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)


func _make_std(albedo: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


func _build_room_shell() -> void:
	var shell := Node3D.new()
	shell.name = "RoomShell"
	add_child(shell)

	var w: float = ROOM_HALF_W * 2.0
	var d: float = ROOM_HALF_D * 2.0
	var h: float = ROOM_HEIGHT

	# Floor with custom tiled shader
	var floor_mesh := MeshInstance3D.new()
	floor_mesh.name = "LabFloor"
	var fm := PlaneMesh.new()
	fm.size = Vector2(w, d)
	floor_mesh.mesh = fm
	_floor_mat = ShaderMaterial.new()
	_floor_mat.shader = load("res://shaders/lab_floor.gdshader") as Shader
	_floor_mat.render_priority = -10
	_floor_mat.set_shader_parameter("chamber_center", Vector2.ZERO)
	_floor_mat.set_shader_parameter("chamber_radius", CHAMBER_RADIUS)
	floor_mesh.material_override = _floor_mat
	shell.add_child(floor_mesh)

	# Floor physics collider
	var fb := StaticBody3D.new()
	var fc := CollisionShape3D.new()
	var fbox := BoxShape3D.new()
	fbox.size = Vector3(w + 1.0, 0.2, d + 1.0)
	fc.shape = fbox
	fc.position = Vector3(0.0, -0.1, 0.0)
	fb.add_child(fc)
	shell.add_child(fb)

	# Ceiling
	_add_box(shell, "Ceiling", Vector3(w + 0.2, 0.14, d + 0.2), Vector3(0.0, h + 0.07, 0.0), _mat_ceiling)

	# 4 walls
	_add_box(shell, "WallBack", Vector3(w + 0.2, h, 0.16), Vector3(0.0, h * 0.5, -ROOM_HALF_D - 0.08), _mat_wall)
	_add_box(shell, "WallFront", Vector3(w + 0.2, h, 0.16), Vector3(0.0, h * 0.5, ROOM_HALF_D + 0.08), _mat_wall)
	_add_box(shell, "WallLeft", Vector3(0.16, h, d + 0.2), Vector3(-ROOM_HALF_W - 0.08, h * 0.5, 0.0), _mat_wall)
	_add_box(shell, "WallRight", Vector3(0.16, h, d + 0.2), Vector3(ROOM_HALF_W + 0.08, h * 0.5, 0.0), _mat_wall)

	# Lower dado wainscoting & horizontal stainless rail
	_add_box(shell, "DadoBack", Vector3(w, 0.96, 0.03), Vector3(0.0, 0.48, -ROOM_HALF_D + 0.015), _mat_dado)
	_add_box(shell, "DadoFront", Vector3(w, 0.96, 0.03), Vector3(0.0, 0.48, ROOM_HALF_D - 0.015), _mat_dado)
	_add_box(shell, "DadoLeft", Vector3(0.03, 0.96, d), Vector3(-ROOM_HALF_W + 0.015, 0.48, 0.0), _mat_dado)
	_add_box(shell, "DadoRight", Vector3(0.03, 0.96, d), Vector3(ROOM_HALF_W - 0.015, 0.48, 0.0), _mat_dado)

	_add_box(shell, "RailBack", Vector3(w, 0.04, 0.045), Vector3(0.0, 0.97, -ROOM_HALF_D + 0.022), _mat_trim)
	_add_box(shell, "RailFront", Vector3(w, 0.04, 0.045), Vector3(0.0, 0.97, ROOM_HALF_D - 0.022), _mat_trim)
	_add_box(shell, "RailLeft", Vector3(0.045, 0.04, d), Vector3(-ROOM_HALF_W + 0.022, 0.97, 0.0), _mat_trim)
	_add_box(shell, "RailRight", Vector3(0.045, 0.04, d), Vector3(ROOM_HALF_W - 0.022, 0.97, 0.0), _mat_trim)

	# Architectural wall pilasters for VR depth rhythm
	for x_p: float in [-4.92, -2.5, 0.0, 2.5, 4.92]:
		_add_box(shell, "PilasterB", Vector3(0.16, h, 0.10), Vector3(x_p, h * 0.5, -ROOM_HALF_D + 0.05), _mat_metal_dark)
		if absf(x_p) > 1.2:
			_add_box(shell, "PilasterF", Vector3(0.16, h, 0.10), Vector3(x_p, h * 0.5, ROOM_HALF_D - 0.05), _mat_metal_dark)
	for z_p: float in [-2.4, 0.0, 2.4]:
		_add_box(shell, "PilasterL", Vector3(0.10, h, 0.16), Vector3(-ROOM_HALF_W + 0.05, h * 0.5, z_p), _mat_metal_dark)
		_add_box(shell, "PilasterR", Vector3(0.10, h, 0.16), Vector3(ROOM_HALF_W - 0.05, h * 0.5, z_p), _mat_metal_dark)

	# Perimeter cyan cove LED strip right under ceiling
	var cove_y: float = h - 0.10
	_add_box(shell, "CoveB", Vector3(w - 0.2, 0.032, 0.032), Vector3(0.0, cove_y, -ROOM_HALF_D + 0.04), _mat_led_cyan)
	_add_box(shell, "CoveF", Vector3(w - 0.2, 0.032, 0.032), Vector3(0.0, cove_y, ROOM_HALF_D - 0.04), _mat_led_cyan)
	_add_box(shell, "CoveL", Vector3(0.032, 0.032, d - 0.2), Vector3(-ROOM_HALF_W + 0.04, cove_y, 0.0), _mat_led_cyan)
	_add_box(shell, "CoveR", Vector3(0.032, 0.032, d - 0.2), Vector3(ROOM_HALF_W - 0.04, cove_y, 0.0), _mat_led_cyan)

	# Recessed ceiling light bars over the 3 table sides + subtle ceiling beams
	_add_box(shell, "CeilLightBack", Vector3(5.6, 0.035, 0.18), Vector3(-0.2, h - 0.02, -3.55), _mat_led_warm)
	_add_box(shell, "CeilLightLeft", Vector3(0.18, 0.035, 5.6), Vector3(-3.85, h - 0.02, 0.15), _mat_led_warm)
	_add_box(shell, "CeilLightRight", Vector3(0.18, 0.035, 5.6), Vector3(3.85, h - 0.02, 0.15), _mat_led_warm)

	# Rear airlock double-door behind player spawn (finished 360-deg room)
	_add_box(shell, "DoorFrame", Vector3(2.25, 2.52, 0.10), Vector3(0.0, 1.26, ROOM_HALF_D - 0.05), _mat_metal_dark)
	_add_box(shell, "DoorLeft", Vector3(0.98, 2.38, 0.08), Vector3(-0.505, 1.19, ROOM_HALF_D - 0.06), _mat_door)
	_add_box(shell, "DoorRight", Vector3(0.98, 2.38, 0.08), Vector3(0.505, 1.19, ROOM_HALF_D - 0.06), _mat_door)
	_add_box(shell, "DoorGlowL", Vector3(0.03, 2.34, 0.03), Vector3(-1.08, 1.19, ROOM_HALF_D - 0.10), _mat_led_cyan)
	_add_box(shell, "DoorGlowR", Vector3(0.03, 2.34, 0.03), Vector3(1.08, 1.19, ROOM_HALF_D - 0.10), _mat_led_cyan)
	_add_box(shell, "DoorHandleL", Vector3(0.04, 0.42, 0.05), Vector3(-0.10, 1.12, ROOM_HALF_D - 0.11), _mat_trim)
	_add_box(shell, "DoorHandleR", Vector3(0.04, 0.42, 0.05), Vector3(0.10, 1.12, ROOM_HALF_D - 0.11), _mat_trim)

	var door_sign := Label3D.new()
	door_sign.text = "SECTOR 01  •  AYURVEDA ANATOMY LAB"
	if _ui_font_latin_bold != null:
		door_sign.font = _ui_font_latin_bold
	door_sign.font_size = 96
	door_sign.pixel_size = 0.00078
	door_sign.outline_size = 0
	door_sign.shaded = false
	door_sign.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	door_sign.modulate = Color(0.68, 0.92, 1.0, 1.0)
	door_sign.position = Vector3(0.0, 2.76, ROOM_HALF_D - 0.09)
	door_sign.rotation = Vector3(0.0, PI, 0.0)
	shell.add_child(door_sign)


func _build_experiment_chamber() -> void:
	# Open experiment chamber: circular glowing emitters at bottom & top — NO glass cylinder!
	var chamber := Node3D.new()
	chamber.name = "ExperimentChamber"
	add_child(chamber)

	var ring_shader := load("res://shaders/chamber_ring.gdshader") as Shader
	var beam_shader := load("res://shaders/chamber_beam.gdshader") as Shader

	# --- Bottom metallic pad & circular light disc ---
	var bot_base := MeshInstance3D.new()
	var bb_cyl := CylinderMesh.new()
	bb_cyl.top_radius = CHAMBER_RADIUS + 0.08
	bb_cyl.bottom_radius = CHAMBER_RADIUS + 0.18
	bb_cyl.height = 0.055
	bb_cyl.radial_segments = 48
	bot_base.mesh = bb_cyl
	bot_base.material_override = _mat_metal_dark
	bot_base.position = Vector3(0.0, 0.0275, 0.0)
	chamber.add_child(bot_base)

	var bot_trim := MeshInstance3D.new()
	var bt_torus := TorusMesh.new()
	bt_torus.inner_radius = CHAMBER_RADIUS + 0.02
	bt_torus.outer_radius = CHAMBER_RADIUS + 0.075
	bt_torus.rings = 48
	bt_torus.ring_segments = 16
	bot_trim.mesh = bt_torus
	bot_trim.material_override = _mat_trim
	bot_trim.position = Vector3(0.0, 0.056, 0.0)
	chamber.add_child(bot_trim)

	var bot_ring := MeshInstance3D.new()
	var br_plane := PlaneMesh.new()
	br_plane.size = Vector2(CHAMBER_RADIUS * 2.04, CHAMBER_RADIUS * 2.04)
	bot_ring.mesh = br_plane
	_bottom_ring_mat = ShaderMaterial.new()
	_bottom_ring_mat.shader = ring_shader
	_bottom_ring_mat.render_priority = -4
	_bottom_ring_mat.set_shader_parameter("spin_speed", 0.25)
	_bottom_ring_mat.set_shader_parameter("emission_strength", 2.1)
	_bottom_ring_mat.set_shader_parameter("fill_glow", 0.26)
	bot_ring.material_override = _bottom_ring_mat
	bot_ring.position = Vector3(0.0, 0.060, 0.0)
	chamber.add_child(bot_ring)

	# Bottom soft upward light curtain (open, fades rapidly)
	var bot_beam := MeshInstance3D.new()
	var bb_cone := CylinderMesh.new()
	bb_cone.top_radius = CHAMBER_RADIUS * 0.90
	bb_cone.bottom_radius = CHAMBER_RADIUS * 0.88
	bb_cone.height = chamber_beam_height_bottom
	bb_cone.radial_segments = 40
	bb_cone.cap_top = false
	bb_cone.cap_bottom = false
	bot_beam.mesh = bb_cone
	_bottom_beam_mat = ShaderMaterial.new()
	_bottom_beam_mat.shader = beam_shader
	_bottom_beam_mat.render_priority = -3
	_bottom_beam_mat.set_shader_parameter("invert_y", false)
	_bottom_beam_mat.set_shader_parameter("opacity", 0.38)
	_bottom_beam_mat.set_shader_parameter("fade_power", 1.9)
	bot_beam.material_override = _bottom_beam_mat
	bot_beam.position = Vector3(0.0, 0.06 + chamber_beam_height_bottom * 0.5, 0.0)
	chamber.add_child(bot_beam)

	# --- Top suspended fixture & circular light disc ---
	var top_y: float = 3.32
	var top_housing := MeshInstance3D.new()
	var th_cyl := CylinderMesh.new()
	th_cyl.top_radius = CHAMBER_RADIUS + 0.16
	th_cyl.bottom_radius = CHAMBER_RADIUS + 0.06
	th_cyl.height = 0.08
	th_cyl.radial_segments = 48
	top_housing.mesh = th_cyl
	top_housing.material_override = _mat_metal_dark
	top_housing.position = Vector3(0.0, top_y + 0.04, 0.0)
	chamber.add_child(top_housing)

	var top_trim := MeshInstance3D.new()
	var tt_torus := TorusMesh.new()
	tt_torus.inner_radius = CHAMBER_RADIUS + 0.01
	tt_torus.outer_radius = CHAMBER_RADIUS + 0.065
	tt_torus.rings = 48
	tt_torus.ring_segments = 16
	top_trim.mesh = tt_torus
	top_trim.material_override = _mat_trim
	top_trim.position = Vector3(0.0, top_y, 0.0)
	chamber.add_child(top_trim)

	# 4 slim structural ceiling struts holding the top emitter halo
	for i: int in 4:
		var ang: float = i * PI * 0.5 + PI * 0.25
		var strut_pos := Vector3(cos(ang) * (CHAMBER_RADIUS * 0.88), (top_y + 0.08 + ROOM_HEIGHT) * 0.5, sin(ang) * (CHAMBER_RADIUS * 0.88))
		_add_box(chamber, "Strut_%d" % i, Vector3(0.055, ROOM_HEIGHT - (top_y + 0.08), 0.055), strut_pos, _mat_metal_dark)

	var top_ring := MeshInstance3D.new()
	var tr_plane := PlaneMesh.new()
	tr_plane.size = Vector2(CHAMBER_RADIUS * 2.00, CHAMBER_RADIUS * 2.00)
	top_ring.mesh = tr_plane
	_top_ring_mat = ShaderMaterial.new()
	_top_ring_mat.shader = ring_shader
	_top_ring_mat.render_priority = -4
	_top_ring_mat.set_shader_parameter("spin_speed", -0.22)
	_top_ring_mat.set_shader_parameter("emission_strength", 2.25)
	_top_ring_mat.set_shader_parameter("fill_glow", 0.30)
	top_ring.material_override = _top_ring_mat
	top_ring.position = Vector3(0.0, top_y - 0.004, 0.0)
	top_ring.rotation = Vector3(PI, 0.0, 0.0)
	chamber.add_child(top_ring)

	# Top soft downward light curtain
	var top_beam := MeshInstance3D.new()
	var tb_cone := CylinderMesh.new()
	tb_cone.top_radius = CHAMBER_RADIUS * 0.86
	tb_cone.bottom_radius = CHAMBER_RADIUS * 0.90
	tb_cone.height = chamber_beam_height_top
	tb_cone.radial_segments = 40
	tb_cone.cap_top = false
	tb_cone.cap_bottom = false
	top_beam.mesh = tb_cone
	_top_beam_mat = ShaderMaterial.new()
	_top_beam_mat.shader = beam_shader
	_top_beam_mat.render_priority = -3
	_top_beam_mat.set_shader_parameter("invert_y", true)
	_top_beam_mat.set_shader_parameter("opacity", 0.34)
	_top_beam_mat.set_shader_parameter("fade_power", 1.9)
	top_beam.material_override = _top_beam_mat
	top_beam.position = Vector3(0.0, top_y - 0.006 - chamber_beam_height_top * 0.5, 0.0)
	chamber.add_child(top_beam)


func _build_wall_cabinets_and_signage() -> void:
	var wall_props := Node3D.new()
	wall_props.name = "WallProps"
	add_child(wall_props)

	# Back wall upper cabinets above Chemistry Bench
	_add_wall_cabinet_row(wall_props, Vector3(-2.65, 2.38, -ROOM_HALF_D + 0.22), Vector3(4.1, 0.72, 0.36), 4, 0.0)
	# Left wall upper cabinets above return arm
	_add_wall_cabinet_row(wall_props, Vector3(-ROOM_HALF_W + 0.22, 2.38, -2.05), Vector3(2.8, 0.72, 0.36), 3, PI * 0.5)
	# Right wall upper cabinets over right front side bench
	_add_wall_cabinet_row(wall_props, Vector3(ROOM_HALF_W - 0.22, 2.38, 3.25), Vector3(2.1, 0.72, 0.36), 2, -PI * 0.5)

	# Back-right suite sign centered cleanly inside bay [0.08..2.42] above whiteboard
	_add_wall_plaque(
		wall_props,
		Vector3(1.48, 2.50, -ROOM_HALF_D + 0.045),
		0.0,
		Vector2(1.68, 0.48),
		"ANATOMY SUITE 01",
		"Ayurveda  •  Experiment Chamber"
	)

	# Left wall reference plaque centered inside bay [0.08..2.32] above skeleton
	_add_wall_plaque(
		wall_props,
		Vector3(-ROOM_HALF_W + 0.045, 2.38, 1.20),
		PI * 0.5,
		Vector2(1.76, 0.66),
		"SAPTA TWACHA",
		"Avabhasini • Lohita • Shweta\nTamra • Vedini • Rohini • Mamsadhara"
	)

	# Right wall reference plaque centered inside bay [-2.32..-0.08] above dissection bay
	_add_wall_plaque(
		wall_props,
		Vector3(ROOM_HALF_W - 0.045, 2.42, -1.20),
		-PI * 0.5,
		Vector2(1.76, 0.66),
		"CLINICAL STATION",
		"Vrihi Pramana Scale\nSurface & Deep Layer Study"
	)


func _add_wall_cabinet_row(parent: Node3D, center: Vector3, total_size: Vector3, doors: int, yaw: float) -> void:
	var row := Node3D.new()
	row.position = center
	row.rotation = Vector3(0.0, yaw, 0.0)
	parent.add_child(row)

	_add_box(row, "Body", total_size, Vector3.ZERO, _mat_cabinet)
	_add_box(row, "TopTrim", Vector3(total_size.x + 0.02, 0.04, total_size.z + 0.02), Vector3(0.0, total_size.y * 0.5 + 0.01, 0.0), _mat_metal_dark)
	_add_box(row, "UnderLED", Vector3(total_size.x - 0.14, 0.018, 0.03), Vector3(0.0, -total_size.y * 0.5 - 0.01, 0.06), _mat_led_cyan)

	var door_w: float = total_size.x / float(maxi(doors, 1))
	for i: int in doors:
		var dx: float = -total_size.x * 0.5 + door_w * (float(i) + 0.5)
		_add_box(row, "Seam_%d" % i, Vector3(0.012, total_size.y - 0.06, 0.015), Vector3(dx - door_w * 0.5, 0.0, total_size.z * 0.5 + 0.004), _mat_metal_dark)
		_add_box(row, "Handle_%d" % i, Vector3(0.14, 0.02, 0.035), Vector3(dx, -total_size.y * 0.5 + 0.11, total_size.z * 0.5 + 0.02), _mat_trim)


func _add_wall_plaque(parent: Node3D, pos: Vector3, yaw: float, size: Vector2, title: String, subtitle: String) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation = Vector3(0.0, yaw, 0.0)
	parent.add_child(root)

	var backing_mat := _make_std(Color(0.055, 0.09, 0.145, 1.0), 0.62, 0.20)
	_add_box(root, "Backing", Vector3(size.x, size.y, 0.03), Vector3.ZERO, backing_mat)
	_add_box(root, "BarTop", Vector3(size.x, 0.026, 0.040), Vector3(0.0, size.y * 0.5 - 0.013, 0.005), _mat_led_cyan)
	_add_box(root, "BarBot", Vector3(size.x, 0.020, 0.040), Vector3(0.0, -size.y * 0.5 + 0.010, 0.005), _mat_led_cyan)

	var t := Label3D.new()
	t.text = title
	if _ui_font_latin_bold != null:
		t.font = _ui_font_latin_bold
	t.font_size = 112
	t.pixel_size = 0.00086
	t.outline_size = 0
	t.shaded = false
	t.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	t.modulate = Color(0.92, 0.98, 1.0, 1.0)
	t.position = Vector3(0.0, size.y * 0.20, 0.024)
	root.add_child(t)

	var s := Label3D.new()
	s.text = subtitle
	if _ui_font_latin_bold != null:
		s.font = _ui_font_latin_bold
	s.font_size = 76
	s.pixel_size = 0.00072
	s.outline_size = 0
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	s.line_spacing = 8.0
	s.modulate = Color(0.76, 0.92, 1.0, 1.0)
	s.position = Vector3(0.0, -size.y * 0.18, 0.024)
	root.add_child(s)


func _build_tables_and_props() -> void:
	var furniture := Node3D.new()
	furniture.name = "FurnitureAndProps"
	add_child(furniture)

	# ------------------------------------------------------------------
	# SIDE 1 (Back) + SIDE 2 (Left): L-shaped Chemistry Lab Table
	# ------------------------------------------------------------------
	var chem_scale: float = 0.78
	var chem_y_offset: float = 0.100 * chem_scale # keeps bottom feet flush at Y=0
	var chem_pos := Vector3(-3.14, chem_y_offset, -3.02)
	var chem_top_y: float = 1.098 * chem_scale + chem_y_offset # ~0.934 m

	var chem := _spawn_glb(furniture, "res://assests/models/chemistry_lab_table.glb", "ChemBench_L", chem_pos, Vector3(0.0, 0.0, 0.0), chem_scale)
	if chem != null:
		_tune_chemistry_table_materials(chem)
	# Register 2 obstacle rects matching the L-shaped arms
	_obstacle_rects.append(Rect2(-4.95, -4.80, 4.92, 2.22)) # Back wide arm
	_obstacle_rects.append(Rect2(-4.95, -2.60, 0.90, 2.08)) # Left narrow return arm

	# Props on Back arm of ChemBench_L (avoid built-in faucets around X=-1.66..-1.30, Z=-3.32..-3.11)
	_place_prop(furniture, "res://assests/models/microscope.glb", "Microscope_Back", Vector3(-4.15, chem_top_y, -3.85), 28.0, 0.012)
	_place_glassware(furniture, "Glassware_Back", Vector3(-3.00, chem_top_y, -3.62), 0.16, 12.0)
	_place_prop(furniture, "res://assests/models/bunsen_burner.glb", "Bunsen_Back", Vector3(-2.30, chem_top_y, -3.32), -22.0, 1.15)
	_place_prop(furniture, "res://assests/models/metal_tray.glb", "Tray_Back", Vector3(-0.72, chem_top_y, -3.22), 14.0, 1.0)
	_place_syringe(furniture, "Syringe_Back", Vector3(-0.72, chem_top_y + 0.024, -3.22), 38.0, 0.85)
	_place_prop(furniture, "res://assests/models/document_file_folder.glb", "Folder_Back", Vector3(-0.72, chem_top_y, -3.85), -18.0, 0.075)
	_place_prop(furniture, "res://assests/models/document_letter_tray__documents_organizer.glb", "LetterTray_Back", Vector3(-0.54, chem_top_y, -4.34), 0.0, 1.0)

	# Props on Left arm of ChemBench_L
	_place_prop(furniture, "res://assests/models/microscope.glb", "Microscope_Left", Vector3(-4.48, chem_top_y, -1.92), 92.0, 0.012)
	_place_prop(furniture, "res://assests/models/optimized/clipboard_opt.glb", "Clipboard_Left", Vector3(-4.46, chem_top_y, -1.16), 74.0, 1.0)
	_place_prop(furniture, "res://assests/models/bunsen_burner.glb", "Bunsen_Left", Vector3(-4.52, chem_top_y, -2.55), 82.0, 1.1)

	# Back-Right: Rolling Whiteboard with Sapta Twacha reference chart
	var wb := _place_prop(furniture, "res://assests/models/low_poly_whiteboard.glb", "Whiteboard_Back", Vector3(1.58, 0.0, -4.22), 90.0, 0.56)
	if wb != null:
		_tune_whiteboard_materials(wb)
		var wb_title := Label3D.new()
		wb_title.text = "SAPTA TWACHA"
		if _ui_font_latin_bold != null:
			wb_title.font = _ui_font_latin_bold
		wb_title.font_size = 96
		wb_title.pixel_size = 0.00084
		wb_title.outline_size = 0
		wb_title.shaded = false
		wb_title.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		wb_title.modulate = Color(0.04, 0.14, 0.30, 1.0)
		wb_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		wb_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wb_title.position = Vector3(1.58, 1.77, -4.165)
		furniture.add_child(wb_title)

		var wb_note := Label3D.new()
		wb_note.text = "1. Avabhasini   —   1/18 Vrihi\n2. Lohita           —   1/16 Vrihi\n3. Shweta          —   1/12 Vrihi\n4. Tamra            —   1/8 Vrihi\n5. Vedini            —   1/5 Vrihi\n6. Rohini            —   1 Vrihi\n7. Mamsadhara   —   2 Vrihi"
		if _ui_font_latin_bold != null:
			wb_note.font = _ui_font_latin_bold
		wb_note.font_size = 76
		wb_note.pixel_size = 0.00066
		wb_note.outline_size = 0
		wb_note.shaded = false
		wb_note.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		wb_note.line_spacing = 10.0
		wb_note.modulate = Color(0.06, 0.14, 0.26, 1.0)
		wb_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		wb_note.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		wb_note.position = Vector3(0.92, 1.35, -4.165)
		furniture.add_child(wb_note)
	_obstacle_rects.append(Rect2(0.65, -4.56, 1.86, 0.68))
	_add_contact_shadow(furniture, "Shadow_ChamberPad", Vector2(0.0, 0.0), Vector2(3.3, 3.3), false)
	_add_contact_shadow(furniture, "Shadow_ChemBack", Vector2(-2.55, -3.75), Vector2(5.4, 2.35), true)
	_add_contact_shadow(furniture, "Shadow_ChemLeft", Vector2(-4.48, -1.62), Vector2(1.4, 2.55), true)
	_add_contact_shadow(furniture, "Shadow_Whiteboard", Vector2(1.58, -4.22), Vector2(2.15, 0.92), true)
	_add_contact_shadow(furniture, "Shadow_SinkCounter", Vector2(3.86, -4.34), Vector2(2.35, 1.25), true)
	_add_contact_shadow(furniture, "Shadow_SkeletonPed", Vector2(-4.05, 1.05), Vector2(1.45, 1.45), false)
	_add_contact_shadow(furniture, "Shadow_SideLeft", Vector2(-4.52, 3.05), Vector2(1.22, 2.18), true)
	_add_contact_shadow(furniture, "Shadow_AutopsyBay", Vector2(3.82, -0.82), Vector2(2.45, 3.65), true)
	_add_contact_shadow(furniture, "Shadow_MedScreen", Vector2(4.10, 1.86), Vector2(1.38, 0.85), true, -25.0)
	_add_contact_shadow(furniture, "Shadow_SideRight", Vector2(4.52, 3.38), Vector2(1.22, 2.08), true)

	# Back-Right Sink Counter with recessed kitchen_sink.glb
	var sink_counter_pos := Vector3(3.86, 0.0, -4.34)
	_build_sink_table(furniture, sink_counter_pos, Vector3(1.92, 0.90, 0.80))
	_place_glassware(furniture, "Glassware_Sink", Vector3(3.22, 0.90, -4.32), 0.14, -18.0)
	_obstacle_rects.append(Rect2(2.90, -4.76, 1.96, 0.84))

	# ------------------------------------------------------------------
	# SIDE 2 (Left Front): Skeleton Stand + Side Table with Documents
	# ------------------------------------------------------------------
	var ped_pos := Vector3(-4.05, 0.0, 1.05)
	var ped := MeshInstance3D.new()
	var ped_cyl := CylinderMesh.new()
	ped_cyl.top_radius = 0.42
	ped_cyl.bottom_radius = 0.46
	ped_cyl.height = 0.14
	ped_cyl.radial_segments = 32
	ped.mesh = ped_cyl
	ped.material_override = _mat_metal_dark
	ped.position = ped_pos + Vector3(0.0, 0.07, 0.0)
	furniture.add_child(ped)

	var ped_ring := MeshInstance3D.new()
	var pt := TorusMesh.new()
	pt.inner_radius = 0.39
	pt.outer_radius = 0.425
	pt.rings = 32
	pt.ring_segments = 12
	ped_ring.mesh = pt
	ped_ring.material_override = _mat_led_cyan
	ped_ring.position = ped_pos + Vector3(0.0, 0.142, 0.0)
	furniture.add_child(ped_ring)

	_place_prop(furniture, "res://assests/models/optimized/skeleton_opt.glb", "SkeletonDisplay", Vector3(-4.05, 0.14, 1.05), 90.0, 0.25)
	_obstacle_rects.append(Rect2(-4.54, 0.56, 0.98, 0.98))

	_build_side_table(furniture, "SideTable_LeftFront", Vector3(-4.52, 0.0, 3.05), Vector3(0.74, 0.88, 1.76), 1.0)
	_place_prop(furniture, "res://assests/models/document_letter_tray__documents_organizer.glb", "LetterTray_Left", Vector3(-4.52, 0.88, 2.52), 90.0, 1.0)
	_place_prop(furniture, "res://assests/models/optimized/clipboard_opt.glb", "Clipboard_LeftFront", Vector3(-4.48, 0.88, 3.10), 108.0, 1.0)
	_place_prop(furniture, "res://assests/models/document_file_folder.glb", "Folder_LeftFront", Vector3(-4.52, 0.88, 3.55), 76.0, 0.075)
	_obstacle_rects.append(Rect2(-4.92, 2.15, 0.80, 1.80))

	# ------------------------------------------------------------------
	# SIDE 3 (Right): Autopsy Lab Set + Green Medical Screen + Side Table
	# ------------------------------------------------------------------
	# Rotate 180 deg so blue curtain sits against Right wall (+X) and dissection table faces into room
	var autopsy := _place_prop(furniture, "res://assests/models/autopsy_lab_-_assets.glb", "AutopsyBay", Vector3(3.82, 0.0, -0.82), 180.0, 1.0)
	if autopsy != null:
		_tune_autopsy_materials(autopsy)
	_obstacle_rects.append(Rect2(2.85, -2.55, 2.05, 3.20))

	_place_prop(furniture, "res://assests/models/the_screen_is_medical.glb", "MedicalScreenGreen", Vector3(4.10, 0.0, 1.86), -25.0, 0.00084)
	_obstacle_rects.append(Rect2(3.55, 1.25, 1.25, 1.20))

	_build_side_table(furniture, "SideTable_RightFront", Vector3(4.52, 0.0, 3.38), Vector3(0.74, 0.88, 1.66), -1.0)
	_place_prop(furniture, "res://assests/models/metal_tray.glb", "Tray_Right", Vector3(4.48, 0.88, 2.98), -84.0, 1.0)
	_place_syringe(furniture, "Syringe_Right", Vector3(4.48, 0.904, 2.98), -62.0, 0.85)
	_place_prop(furniture, "res://assests/models/microscope.glb", "Microscope_Right", Vector3(4.48, 0.88, 3.68), -102.0, 0.0115)
	_obstacle_rects.append(Rect2(4.12, 2.52, 0.80, 1.72))


func _build_side_table(parent: Node3D, node_name: String, base_pos: Vector3, size: Vector3, facing_x: float) -> void:
	var root := Node3D.new()
	root.name = node_name
	root.position = base_pos
	parent.add_child(root)

	# Countertop
	_add_box(root, "Top", Vector3(size.x, 0.055, size.z), Vector3(0.0, size.y - 0.0275, 0.0), _mat_counter)
	# Cabinet body recessed slightly
	var cab_w: float = size.x - 0.06
	var cab_h: float = size.y - 0.14
	var cab_d: float = size.z - 0.08
	var cab_cy: float = (size.y - 0.055) * 0.5 + 0.04
	_add_box(root, "Cabinet", Vector3(cab_w, cab_h, cab_d), Vector3(0.0, cab_cy, 0.0), _mat_cabinet)
	# Kickplate base
	_add_box(root, "Kick", Vector3(size.x - 0.12, 0.09, size.z - 0.12), Vector3(0.0, 0.045, 0.0), _mat_metal_dark)

	# Cabinet door seams & steel handles matching ChemBench_L style
	var face_x: float = facing_x * (cab_w * 0.5 + 0.005)
	_add_box(root, "SeamMid", Vector3(0.012, cab_h - 0.06, 0.012), Vector3(face_x, cab_cy, 0.0), _mat_metal_dark)
	_add_box(root, "SeamTopDrawer", Vector3(0.012, 0.012, cab_d - 0.08), Vector3(face_x, cab_cy + cab_h * 0.24, 0.0), _mat_metal_dark)
	for side_z: float in [-cab_d * 0.25, cab_d * 0.25]:
		_add_box(root, "HandleTop_%d" % int(signf(side_z)), Vector3(0.032, 0.018, 0.14), Vector3(face_x + facing_x * 0.016, cab_cy + cab_h * 0.36, side_z), _mat_trim)
		_add_box(root, "HandleDoor_%d" % int(signf(side_z)), Vector3(0.032, 0.018, 0.14), Vector3(face_x + facing_x * 0.016, cab_cy + cab_h * 0.12, side_z), _mat_trim)


func _build_sink_table(parent: Node3D, base_pos: Vector3, size: Vector3) -> void:
	var root := Node3D.new()
	root.name = "SinkCounter_BackRight"
	root.position = base_pos
	parent.add_child(root)

	# Full-height solid cabinet apron enclosing the recessed sink basin cleanly (zero gap from any angle)
	var cab_h: float = size.y - 0.14
	var cab_cy: float = cab_h * 0.5 + 0.09
	var cab_d: float = size.z - 0.06
	var cab_w: float = size.x - 0.06
	_add_box(root, "CabinetLeft", Vector3(size.x * 0.44, cab_h, cab_d), Vector3(-size.x * 0.265, cab_cy, 0.0), _mat_cabinet)
	_add_box(root, "CabinetLowerRight", Vector3(size.x * 0.56, cab_h * 0.56, cab_d), Vector3(size.x * 0.21, cab_h * 0.28 + 0.09, 0.0), _mat_cabinet)
	_add_box(root, "CabinetFrontApron", Vector3(cab_w, cab_h, 0.055), Vector3(0.0, cab_cy, cab_d * 0.5 - 0.0275), _mat_cabinet)
	_add_box(root, "CabinetBackApron", Vector3(cab_w, cab_h, 0.055), Vector3(0.0, cab_cy, -cab_d * 0.5 + 0.0275), _mat_cabinet)
	_add_box(root, "CabinetRightSide", Vector3(0.055, cab_h, cab_d), Vector3(cab_w * 0.5 - 0.0275, cab_cy, 0.0), _mat_cabinet)
	_add_box(root, "Kick", Vector3(size.x - 0.08, 0.09, size.z - 0.12), Vector3(0.0, 0.045, 0.0), _mat_metal_dark)

	# Matching front seams and horizontal steel handles
	var face_z: float = cab_d * 0.5 + 0.005
	_add_box(root, "Seam_1", Vector3(0.012, cab_h - 0.06, 0.012), Vector3(-cab_w * 0.10, cab_cy, face_z), _mat_metal_dark)
	_add_box(root, "Seam_2", Vector3(0.012, cab_h - 0.06, 0.012), Vector3(cab_w * 0.20, cab_cy, face_z), _mat_metal_dark)
	_add_box(root, "SeamTop", Vector3(cab_w * 0.40, 0.012, 0.012), Vector3(-cab_w * 0.30, cab_cy + cab_h * 0.24, face_z), _mat_metal_dark)
	_add_box(root, "Handle_LTop", Vector3(0.14, 0.018, 0.032), Vector3(-cab_w * 0.30, cab_cy + cab_h * 0.36, face_z + 0.016), _mat_trim)
	_add_box(root, "Handle_LDoor", Vector3(0.14, 0.018, 0.032), Vector3(-cab_w * 0.30, cab_cy + cab_h * 0.12, face_z + 0.016), _mat_trim)
	_add_box(root, "Handle_SinkL", Vector3(0.14, 0.018, 0.032), Vector3(cab_w * 0.05, cab_cy + cab_h * 0.12, face_z + 0.016), _mat_trim)
	_add_box(root, "Handle_SinkR", Vector3(0.14, 0.018, 0.032), Vector3(cab_w * 0.35, cab_cy + cab_h * 0.12, face_z + 0.016), _mat_trim)

	# Countertop split cleanly around the sink basin (sink offset local +0.39, Z=0, rotated -90 deg)
	var top_y: float = size.y - 0.025
	_add_box(root, "TopLeft", Vector3(size.x - 0.86, 0.05, size.z), Vector3(-0.43, top_y, 0.0), _mat_counter)
	_add_box(root, "TopRightEdge", Vector3(0.14, 0.05, size.z), Vector3(size.x * 0.5 - 0.07, top_y, 0.0), _mat_counter)
	_add_box(root, "TopFrontRim", Vector3(0.84, 0.05, 0.14), Vector3(0.39, top_y, size.z * 0.5 - 0.07), _mat_counter)
	_add_box(root, "TopBackRim", Vector3(0.84, 0.05, 0.14), Vector3(0.39, top_y, -size.z * 0.5 + 0.07), _mat_counter)

	var sink := _spawn_glb(root, "res://assests/models/kitchen_sink.glb", "LabSink", Vector3(0.39, size.y - 0.015, 0.0), Vector3(0.0, -90.0, 0.0), 0.94)
	if sink != null:
		# Sink rim sits flush at top surface (local y = +0.023 in raw model)
		sink.position.y = size.y - 0.023 * 0.94 + 0.004


func _place_glassware(parent: Node3D, node_name: String, pos: Vector3, sc: float, yaw_deg: float) -> void:
	var inst := _spawn_glb(parent, "res://assests/models/lab_glassware.glb", node_name, pos, Vector3(0.0, yaw_deg, 0.0), sc)
	if inst == null:
		return
	var floor_plane := inst.find_child("Plane_1", true, false) as Node3D
	if floor_plane != null:
		floor_plane.visible = false
	for node in inst.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh != null and mi.mesh.get_surface_count() > 0:
			var mat := mi.mesh.surface_get_material(0)
			if mat != null and mat.resource_name == "Glass":
				mi.set_surface_override_material(0, _mat_glass_prop)
	_ground_to_y(inst, pos.y)


func _place_syringe(parent: Node3D, node_name: String, pos: Vector3, yaw_deg: float, sc: float) -> void:
	var inst := _spawn_glb(parent, "res://assests/models/medical_syringe.glb", node_name, pos, Vector3(90.0, yaw_deg, 0.0), sc)
	if inst != null:
		_ground_to_y(inst, pos.y)


func _place_prop(parent: Node3D, path: String, node_name: String, pos: Vector3, yaw_deg: float, sc: float) -> Node3D:
	var inst := _spawn_glb(parent, path, node_name, pos, Vector3(0.0, yaw_deg, 0.0), sc)
	if inst != null:
		_ground_to_y(inst, pos.y)
	return inst


func _spawn_glb(parent: Node3D, path: String, node_name: String, pos: Vector3, rot_deg: Vector3, sc: float) -> Node3D:
	var ps := load(path) as PackedScene
	if ps == null:
		push_warning("LabEnvironment: could not load " + path)
		return null
	var inst := ps.instantiate() as Node3D
	inst.name = node_name
	inst.position = pos
	inst.rotation_degrees = rot_deg
	inst.scale = Vector3.ONE * sc
	parent.add_child(inst)
	return inst


func _ground_to_y(node: Node3D, target_y: float) -> void:
	var first: bool = true
	var min_y: float = INF
	var stack: Array[Node] = [node]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is Node3D and not (cur as Node3D).visible:
			continue
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			var b: AABB = mi.global_transform * mi.get_aabb()
			if first or b.position.y < min_y:
				min_y = b.position.y
				first = false
		for c in cur.get_children():
			stack.append(c)
	if not first:
		node.global_position.y += (target_y - min_y)


func _tune_chemistry_table_materials(root: Node3D) -> void:
	var o4 := root.find_child("Object_4", true, false) as MeshInstance3D
	if o4 != null:
		o4.set_surface_override_material(0, _mat_counter)
	var o5 := root.find_child("Object_5", true, false) as MeshInstance3D
	if o5 != null:
		o5.set_surface_override_material(0, _mat_cabinet)
	var o6 := root.find_child("Object_6", true, false) as MeshInstance3D
	if o6 != null:
		o6.set_surface_override_material(0, _mat_trim)
	var o7 := root.find_child("Object_7", true, false) as MeshInstance3D
	if o7 != null:
		o7.set_surface_override_material(0, _mat_metal_dark)


func _tune_whiteboard_materials(root: Node3D) -> void:
	var board := root.find_child("Backboard_Material_002_0", true, false) as MeshInstance3D
	if board != null:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.92, 0.95, 0.98, 1.0)
		mat.roughness = 0.65
		mat.metallic = 0.0
		mat.emission_enabled = true
		mat.emission = Color(0.28, 0.33, 0.39, 1.0)
		mat.emission_energy_multiplier = 0.72
		board.set_surface_override_material(0, mat)


func _tune_autopsy_materials(root: Node3D) -> void:
	# Mobile renderer has no bright skybox/IBL, so pure metallic ORM textures (metal=1.0) turn black.
	var cached: Dictionary = {}
	for node in root.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi.mesh.get_surface_count() == 0:
			continue
		var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
		if src == null:
			continue
		var key: String = src.resource_name
		if key == "DissectionTable_2048" or key == "MedicalLight_1024":
			if not cached.has(key):
				var mat := src.duplicate() as StandardMaterial3D
				mat.metallic = 0.30 if key == "DissectionTable_2048" else 0.42
				mat.roughness = 0.46 if key == "DissectionTable_2048" else 0.38
				mat.albedo_color = Color(0.92, 0.96, 1.0, 1.0)
				cached[key] = mat
			mi.set_surface_override_material(0, cached[key] as Material)


func _add_box(parent: Node3D, node_name: String, size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	var box := BoxMesh.new()
	box.size = size
	mi.mesh = box
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi
