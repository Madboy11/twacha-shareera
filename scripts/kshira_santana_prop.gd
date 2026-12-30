class_name KshiraSantanaProp
extends Node3D

const GLB_PATH: String = "res://assests/models/generated/kshira_santana.glb"
const UI_FONT_BOLD_PATH: String = "res://assests/fonts/NotoSans-Bold.ttf"

@export var animate_enabled: bool = true
@export var cycle_duration: float = 7.2
@export var max_peel_lift: float = 0.22
@export var sway_angle_deg: float = 10.0

var _model_pivot: Node3D = null
var _milk_mesh: MeshInstance3D = null
var _milk_base_y: float = 0.0
var _milk_mat: StandardMaterial3D = null
var _santana_layers: Array[MeshInstance3D] = []
var _santana_base_pos: Array[Vector3] = []
var _santana_mats: Array[StandardMaterial3D] = []
var _elapsed: float = 0.0
var _base_yaw: float = 0.0


func _ready() -> void:
	_base_yaw = rotation.y
	_build_pedestal()
	_build_model()
	_build_caption()
	_apply_animation_frame(0.28)


func set_cycle_phase(phase_0_to_1: float) -> void:
	_elapsed = fposmod(phase_0_to_1, 1.0) * maxf(cycle_duration, 0.5)
	_apply_animation_frame(phase_0_to_1)


func set_animate(enabled: bool) -> void:
	animate_enabled = enabled


func get_layer_count() -> int:
	return _santana_layers.size()


func _process(delta: float) -> void:
	if not animate_enabled or not is_visible_in_tree():
		return
	_elapsed += minf(delta, 0.05)
	var phase: float = fposmod(_elapsed / maxf(cycle_duration, 0.5), 1.0)
	_apply_animation_frame(phase)


func _build_pedestal() -> void:
	var pad := MeshInstance3D.new()
	pad.name = "HoverPad"
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.36
	cyl.bottom_radius = 0.40
	cyl.height = 0.028
	cyl.radial_segments = 36
	pad.mesh = cyl
	pad.position = Vector3(0.0, -0.014, 0.0)
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.06, 0.09, 0.14, 1.0)
	pad_mat.metallic = 0.48
	pad_mat.roughness = 0.42
	pad.material_override = pad_mat
	add_child(pad)

	var ring := MeshInstance3D.new()
	ring.name = "GlowRim"
	var torus := TorusMesh.new()
	torus.inner_radius = 0.36
	torus.outer_radius = 0.382
	torus.rings = 36
	torus.ring_segments = 10
	ring.mesh = torus
	ring.position = Vector3(0.0, 0.002, 0.0)
	var rim_mat := StandardMaterial3D.new()
	rim_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rim_mat.albedo_color = Color(0.96, 0.72, 0.28, 1.0)
	ring.material_override = rim_mat
	add_child(ring)


func _build_model() -> void:
	_model_pivot = Node3D.new()
	_model_pivot.name = "KadhaiPivot"
	add_child(_model_pivot)

	var packed: PackedScene = load(GLB_PATH) as PackedScene
	if packed == null:
		push_error("KshiraSantanaProp: failed to load %s" % GLB_PATH)
		return

	var inst := packed.instantiate() as Node3D
	inst.name = "KshiraSantanaGLB"
	_model_pivot.add_child(inst)

	_milk_mesh = inst.find_child("Milk_Surface", true, false) as MeshInstance3D
	if _milk_mesh != null:
		_milk_base_y = _milk_mesh.position.y
		_milk_mat = _duplicate_std_mat(_milk_mesh)
		if _milk_mat != null:
			_milk_mat.emission_enabled = true
			_milk_mat.emission = Color(1.0, 0.90, 0.70, 1.0)
			_milk_mat.emission_energy_multiplier = 0.08

	_santana_layers.clear()
	_santana_base_pos.clear()
	_santana_mats.clear()

	for i: int in 3:
		var layer_name: String = "Santana_Layer_%02d" % (i + 1)
		var mi := inst.find_child(layer_name, true, false) as MeshInstance3D
		if mi == null:
			continue
		_santana_layers.append(mi)
		_santana_base_pos.append(mi.position)
		var mat: StandardMaterial3D = _duplicate_std_mat(mi)
		if mat != null:
			mat.emission_enabled = true
			mat.emission = Color(1.0, 0.84, 0.48, 1.0)
			mat.emission_energy_multiplier = 0.0
		_santana_mats.append(mat)


func _build_caption() -> void:
	var font_res: Font = load(UI_FONT_BOLD_PATH) as Font if ResourceLoader.exists(UI_FONT_BOLD_PATH) else null

	var plaque := Node3D.new()
	plaque.name = "CaptionPlaque"
	plaque.position = Vector3(0.0, -0.015, 0.455)
	plaque.rotation = Vector3(deg_to_rad(-24.0), 0.0, 0.0)
	add_child(plaque)

	var bg := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.70, 0.112, 0.016)
	bg.mesh = bb
	var bm := StandardMaterial3D.new()
	bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bm.albedo_color = Color(0.018, 0.048, 0.112, 1.0)
	bm.render_priority = 2
	bg.material_override = bm
	bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaque.add_child(bg)

	var rail := MeshInstance3D.new()
	var rb := BoxMesh.new()
	rb.size = Vector3(0.716, 0.008, 0.022)
	rail.mesh = rb
	var rm := StandardMaterial3D.new()
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.96, 0.76, 0.34, 1.0)
	rm.render_priority = 3
	rail.material_override = rm
	rail.position = Vector3(0.0, 0.058, 0.002)
	rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	plaque.add_child(rail)

	var title := Label3D.new()
	title.name = "PropTitle"
	title.text = "Kshira-Santana Analogy"
	if font_res != null:
		title.font = font_res
	title.font_size = 112
	title.pixel_size = 0.00035
	title.outline_size = 0
	title.shaded = false
	title.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	title.modulate = Color(1.0, 0.84, 0.42, 1.0)
	title.render_priority = 4
	title.position = Vector3(0.0, 0.020, 0.012)
	plaque.add_child(title)

	var sub := Label3D.new()
	sub.name = "PropSubtitle"
	sub.text = "Layers forming over boiling milk"
	if font_res != null:
		sub.font = font_res
	sub.font_size = 92
	sub.pixel_size = 0.00029
	sub.outline_size = 0
	sub.shaded = false
	sub.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	sub.modulate = Color(0.78, 0.92, 1.0, 1.0)
	sub.render_priority = 4
	sub.position = Vector3(0.0, -0.024, 0.012)
	plaque.add_child(sub)


func _apply_animation_frame(phase: float) -> void:
	if _model_pivot == null:
		return

	var p: float = fposmod(phase, 1.0)
	_model_pivot.rotation.y = sin(p * TAU) * deg_to_rad(sway_angle_deg)

	# Simmering surface ripple & warm glow
	if _milk_mesh != null:
		_milk_mesh.position.y = _milk_base_y + sin(p * TAU * 4.0) * 0.003
	if _milk_mat != null:
		_milk_mat.emission_energy_multiplier = 0.08 + 0.06 * (0.5 + 0.5 * sin(p * TAU * 3.0))

	# Sequential cream layer lifting (outermost sheet 03 rises highest, then 02, then 01)
	var count: int = _santana_layers.size()
	for i: int in count:
		var layer_mi: MeshInstance3D = _santana_layers[i]
		var base_pos: Vector3 = _santana_base_pos[i]
		# Order from top sheet down or bottom up: Santana_Layer_03 is topmost in kadhai.
		var stack_rank: float = float(i) / float(maxi(count - 1, 1))
		var window_start: float = 0.05 + float(count - 1 - i) * 0.14
		var lift_u: float = _tri_smooth(p, window_start, window_start + 0.24, window_start + 0.44, 0.96)
		var y_lift: float = (0.06 + stack_rank * max_peel_lift) * lift_u
		var tilt_x: float = -deg_to_rad(7.0 + stack_rank * 5.0) * lift_u
		var tilt_z: float = deg_to_rad(5.0 - stack_rank * 3.0) * lift_u

		layer_mi.position = base_pos + Vector3(0.0, y_lift, 0.0)
		layer_mi.rotation = Vector3(tilt_x, 0.0, tilt_z)

		var mat: StandardMaterial3D = _santana_mats[i]
		if mat != null:
			mat.emission_energy_multiplier = 0.03 + 0.26 * lift_u


func _tri_smooth(x: float, rise_start: float, hold_start: float, fall_start: float, fall_end: float) -> float:
	if x < rise_start or x >= fall_end:
		return 0.0
	if x < hold_start:
		return smoothstep(rise_start, hold_start, x)
	if x <= fall_start:
		return 1.0
	return 1.0 - smoothstep(fall_start, fall_end, x)


func _duplicate_std_mat(mi: MeshInstance3D) -> StandardMaterial3D:
	if mi.mesh == null or mi.mesh.get_surface_count() == 0:
		return null
	var src := mi.mesh.surface_get_material(0) as StandardMaterial3D
	if src == null:
		return null
	var dup := src.duplicate() as StandardMaterial3D
	mi.set_surface_override_material(0, dup)
	return dup
