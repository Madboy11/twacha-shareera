extends SceneTree

var _failed: int = 0
var _passed: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func _run_all() -> void:
	var skin_packed: PackedScene = load("res://scenes/components/skin_layer_block.tscn") as PackedScene
	_assert(skin_packed != null, "Load skin_layer_block.tscn")
	var skin: SkinLayerBlock = skin_packed.instantiate() as SkinLayerBlock
	root.add_child(skin)
	await process_frame
	await process_frame

	_assert(skin.get_layer_count() == 7, "SkinLayerBlock has 7 layers")
	var expected_names: Array[String] = ["Avabhasini", "Lohita", "Shweta", "Tamra", "Vedini", "Rohini", "Mamsadhara"]
	var got_names: PackedStringArray = skin.get_layer_names()
	for i in expected_names.size():
		_assert(got_names[i] == expected_names[i], "Layer name %d == %s" % [i, expected_names[i]])

	# Verify physics layer 5 ('ui' bit 16) on all 7 slab hitboxes and all 7 tag hitboxes.
	var ui_areas: Array[Area3D] = []
	_collect_areas(skin, ui_areas)
	_assert(ui_areas.size() == 14, "Expected 14 Area3D hitboxes (7 slabs + 7 tags), got %d" % ui_areas.size())
	var bad_layer_cnt: int = 0
	for a in ui_areas:
		if a.collision_layer != 16 or not a.monitorable:
			bad_layer_cnt += 1
	_assert(bad_layer_cnt == 0, "All 14 Area3D hitboxes on collision_layer 16 and monitorable")

	# Track events and layer_picked.
	var events: Array[String] = []
	var picked: Array[int] = []
	skin.interaction_event.connect(func(eid: String, _p: Dictionary) -> void: events.append(eid))
	skin.layer_picked.connect(func(idx: int) -> void: picked.append(idx))

	# Test explode open/close events + state.
	skin.set_explode(1.0, false)
	_assert(is_equal_approx(skin.get_explode(), 1.0), "Explode set to 1.0")
	_assert("explode_open" in events, "explode_open emitted")
	skin.set_explode(0.0, false)
	_assert("explode_close" in events, "explode_close emitted")

	# Test focus isolation, forceps rule (only layers 0, 2, 5), and Vedini pulse.
	for i in 7:
		skin.set_focus_layer(i)
		var should_have_forceps: bool = (i in [0, 2, 5])
		_assert(skin.is_forceps_visible() == should_have_forceps, "Forceps visibility on layer %d == %s" % [i, str(should_have_forceps)])
	_assert("layer_isolated" in events, "layer_isolated emitted")

	# Check Vedini focus sets pulse_strength > 0 on Vedini slab & Detail_Nerves, and ghosts others.
	skin.set_focus_layer(4, false)
	var vedini_slab: MeshInstance3D = skin.find_child("Layer_05_Vedini", true, false) as MeshInstance3D
	var nerves_mi: MeshInstance3D = skin.find_child("Detail_Nerves", true, false) as MeshInstance3D
	var avab_slab: MeshInstance3D = skin.find_child("Layer_01_Avabhasini", true, false) as MeshInstance3D
	_assert(vedini_slab != null and nerves_mi != null and avab_slab != null, "Key layer meshes exist")
	var v_mat: ShaderMaterial = vedini_slab.get_surface_override_material(0) as ShaderMaterial
	var n_mat: ShaderMaterial = nerves_mi.get_surface_override_material(0) as ShaderMaterial
	var a_mat: ShaderMaterial = avab_slab.get_surface_override_material(0) as ShaderMaterial
	_assert(v_mat != null and float(v_mat.get_shader_parameter("pulse_strength")) > 0.1, "Vedini slab pulses")
	_assert(n_mat != null and float(n_mat.get_shader_parameter("pulse_strength")) > 0.1, "Detail_Nerves pulses")
	_assert(v_mat.shader.resource_path.ends_with("skin_layer_opaque.gdshader"), "Focused hero layer uses opaque shader")
	_assert(a_mat.shader.resource_path.ends_with("skin_layer_focus.gdshader"), "Ghosted shell uses ghost focus shader")
	_assert(float(a_mat.get_shader_parameter("ghost_amount")) >= 0.99, "Avabhasini ghosted when Vedini focused")
	_assert(v_mat != a_mat, "Layer materials are isolated")

	# Near / far / rotate / pick signals.
	skin.set_player_head_position(Vector3(0.0, 0.4, 1.0))
	_assert("enter_near" in events, "enter_near emitted")
	skin.set_player_head_position(Vector3(0.0, 1.0, 3.5))
	_assert("leave_near" in events, "leave_near emitted")
	skin.rotate_inspect(0.25)
	_assert("rotate_inspect" in events, "rotate_inspect emitted")
	skin.pick_layer(2)
	_assert(picked.size() == 1 and picked[0] == 2, "layer_picked(2) emitted")

	# Summary sequence start/stop.
	skin.start_summary_sequence(0.15)
	await create_timer(0.22).timeout
	_assert("summary_step" in events, "summary_step emitted")
	skin.stop_summary_sequence()

	# Test VrihiDisplay modes.
	var vrihi_packed: PackedScene = load("res://scenes/components/vrihi_display.tscn") as PackedScene
	_assert(vrihi_packed != null, "Load vrihi_display.tscn")
	var vrihi: VrihiDisplay = vrihi_packed.instantiate() as VrihiDisplay
	root.add_child(vrihi)
	await process_frame

	var sliced_events: Array[Dictionary] = []
	vrihi.vrihi_sliced.connect(func(d: int, g: int, c: int) -> void: sliced_events.append({"d": d, "g": g, "c": c}))

	for div_n in [18, 16, 12, 8, 5, 1]:
		vrihi.set_division_config(div_n, 1, 1, "test")
		_assert(vrihi.get_divisions() == div_n, "Vrihi divisions == %d" % div_n)
		_assert(not vrihi.is_secondary_visible(), "Secondary grain hidden for grain_count=1")

	vrihi.set_division_config(1, 0, 2, "2 Rice grain")
	_assert(vrihi.get_grain_count() == 2 and vrihi.is_secondary_visible(), "Secondary grain visible for grain_count=2")

	vrihi.set_division_config(18, 1, 1, "")
	vrihi.animate_slice_reveal(0.2)
	_assert(sliced_events.size() == 1 and int(sliced_events[0]["d"]) == 18, "vrihi_sliced emitted")

	skin.queue_free()
	vrihi.queue_free()
	await process_frame

	print("TASK-5 test summary: %d passed, %d failed" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _collect_areas(node: Node, out: Array[Area3D]) -> void:
	if node is Area3D:
		out.append(node as Area3D)
	for c in node.get_children():
		_collect_areas(c, out)
