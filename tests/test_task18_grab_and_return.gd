extends SceneTree

var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_all")


func _check(cond: bool, msg: String) -> void:
	if cond:
		_passed += 1
	else:
		_failed += 1
		push_error("FAIL: " + msg)
		print("FAIL: " + msg)


func _collect_areas(node: Node, out: Array[Area3D]) -> void:
	if node is Area3D:
		out.append(node as Area3D)
	for c: Node in node.get_children():
		_collect_areas(c, out)


func _run_all() -> void:
	# --- 1. Shader compile check for grab_halo.gdshader ---
	var halo_shader: Shader = load("res://shaders/grab_halo.gdshader") as Shader
	_check(halo_shader != null, "Load grab_halo.gdshader")
	if halo_shader != null:
		var uniforms: Array = halo_shader.get_shader_uniform_list()
		_check(uniforms.size() >= 3, "grab_halo.gdshader compiled with uniforms (%d)" % uniforms.size())

	# --- 2. Load MainScene (Ch03 unlocked SkinLayerBlock) ---
	var packed: PackedScene = load("res://scenes/main.tscn") as PackedScene
	_check(packed != null, "Load scenes/main.tscn")
	if packed == null:
		quit(1)
		return

	var main := packed.instantiate() as MainScene
	var director_node: ChapterDirector = main.get_node("ChapterDirector") as ChapterDirector
	director_node.progress_path = "user://test_task18_progress.cfg"
	director_node.persist_progress = false
	root.add_child(main)
	await process_frame
	await process_frame

	var director: ChapterDirector = main.chapter_director
	var audio: AudioDirector = main.audio_director
	var skin: SkinLayerBlock = main.skin_layer_block
	var rig: VRRig = main.vr_rig
	var controls: ChapterControls = main.chapter_controls

	# Keep exact 14 Area3D hitboxes inside SkinLayerBlock (no extra collision area added).
	var skin_areas: Array[Area3D] = []
	_collect_areas(skin, skin_areas)
	_check(skin_areas.size() == 14, "SkinLayerBlock still has exactly 14 Area3D hitboxes (got %d)" % skin_areas.size())

	# Select Ch03 (scroll_layers) -> home scale 0.86, pos (-0.84, 0.82, 0.14)
	director.select_chapter(2)
	await process_frame
	await process_frame
	skin.set_explode(0.0, false)
	await process_frame

	var home: Dictionary = skin.get_home_pose()
	var home_pos: Vector3 = home["position"] as Vector3
	var home_quat: Quaternion = home["quat"] as Quaternion
	var home_scale: float = float(home["scale"])
	_check(home_pos.is_equal_approx(Vector3(-0.84, 0.82, 0.14)), "Ch03 home pos captured accurately")
	_check(absf(home_scale - 0.86) < 0.001, "Ch03 home scale captured accurately (got %.3f)" % home_scale)

	var grab_starts: Array[int] = []
	var grab_ends: Array[int] = [0]
	skin.grab_started.connect(func(n: int) -> void: grab_starts.append(n))
	skin.grab_ended.connect(func() -> void: grab_ends[0] += 1)

	# --- 3. Strict 0.50m proximity check (0.80m blocked, 0.45m allowed) ---
	var local_box: AABB = skin.get_live_local_aabb()
	var xform: Transform3D = skin.model_pivot.global_transform
	var front_surface_world: Vector3 = xform * Vector3(0.0, local_box.get_center().y, local_box.end.z)
	var outward_normal: Vector3 = (xform.basis * Vector3(0.0, 0.0, 1.0)).normalized()

	var far_hand_pos: Vector3 = front_surface_world + outward_normal * 0.80
	var far_dist: float = skin.get_distance_to_point(far_hand_pos)
	_check(absf(far_dist - 0.80) < 0.01, "Distance at 0.80m off front face accurate (got %.3f)" % far_dist)
	_check(not skin.is_point_within_grab_radius(far_hand_pos), "0.80m rejected by grab radius")

	rig.evaluate_hand_grab_state(true, Transform3D(Basis.IDENTITY, far_hand_pos), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(2, 0, 0)))
	_check(not skin.is_grabbed(), "Grip at 0.80m does NOT grab SkinLayerBlock")
	_check(grab_starts.is_empty(), "No grab_started signal emitted at 0.80m")
	_check(skin._halo_alpha_target == 0.0, "Proximity halo stays OFF at 0.80m")

	# Reset grip and move inside 0.45m
	rig.evaluate_hand_grab_state(false, Transform3D(Basis.IDENTITY, far_hand_pos), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(2, 0, 0)))
	var near_hand_pos: Vector3 = front_surface_world + outward_normal * 0.45
	var near_dist: float = skin.get_distance_to_point(near_hand_pos)
	_check(absf(near_dist - 0.45) < 0.01, "Distance at 0.45m off front face accurate (got %.3f)" % near_dist)
	_check(skin.is_point_within_grab_radius(near_hand_pos), "0.45m accepted by grab radius")

	# Hover near without gripping -> proximity halo lerps ON cleanly
	rig.evaluate_hand_grab_state(false, Transform3D(Basis.IDENTITY, near_hand_pos), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(2, 0, 0)))
	_check(not skin.is_grabbed(), "Near without grip does not grab")
	_check(skin._halo_alpha_target > 0.45, "Proximity halo target lights up within 0.50m (got %.2f)" % skin._halo_alpha_target)
	await create_timer(0.18).timeout
	_check(skin.get_halo_alpha() > 0.25, "Proximity halo alpha lerps smoothly visible (got %.2f)" % skin.get_halo_alpha())

	# --- 4. One-hand grab (Right hand): offset preservation + 360° flip ---
	var pose_before_grab: Dictionary = skin.get_world_pose_dict()
	var r_start_pose := Transform3D(Basis.IDENTITY, near_hand_pos)
	rig.evaluate_hand_grab_state(false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(2, 0, 0)), true, r_start_pose)
	_check(skin.is_grabbed() and skin.get_grab_hand_count() == 1, "Right side-trigger grabs at 0.45m")
	_check((skin.get_world_pose_dict()["position"] as Vector3).distance_to(pose_before_grab["position"] as Vector3) < 0.001, "1-hand grab preserves exact offset (zero snap)")
	_check((skin.get_world_pose_dict()["quat"] as Quaternion).angle_to(pose_before_grab["quat"] as Quaternion) < 0.001, "1-hand grab preserves exact orientation (zero snap)")

	# Translate + 180° flip upside-down around X + 90° yaw around Y (full 360°, zero clamp)
	var flip_quat := (Quaternion(Vector3.UP, deg_to_rad(90.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(180.0))).normalized()
	var r_moved_pose := Transform3D(Basis(flip_quat), near_hand_pos + Vector3(0.42, 0.31, 0.28))
	rig.evaluate_hand_grab_state(false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(2, 0, 0)), true, r_moved_pose)
	var flipped_q: Quaternion = skin.get_world_pose_dict()["quat"] as Quaternion
	var expected_q: Quaternion = (flip_quat * (pose_before_grab["quat"] as Quaternion)).normalized()
	_check(flipped_q.angle_to(expected_q) < 0.005, "1-hand 180-deg flip + yaw applies full 360 quaternion (err=%.4f)" % flipped_q.angle_to(expected_q))
	var expected_1h_pos: Vector3 = r_moved_pose.origin + flip_quat * ((pose_before_grab["position"] as Vector3) - r_start_pose.origin)
	_check((skin.get_world_pose_dict()["position"] as Vector3).distance_to(expected_1h_pos) < 0.002, "1-hand rotated position preserves rigid offset")

	# --- 5. Seamless 1 -> 2 hand transition & scale clamp [0.55, 2.40] ---
	var block_at_join: Dictionary = skin.get_world_pose_dict()
	var join_l_pos: Vector3 = (block_at_join["position"] as Vector3) + Vector3(-0.20, 0.15, 0.0)
	var join_r_pos: Vector3 = (block_at_join["position"] as Vector3) + Vector3(0.20, 0.15, 0.0)
	var l_join_pose := Transform3D(Basis.IDENTITY, join_l_pos)
	var r_join_pose := Transform3D(Basis.IDENTITY, join_r_pos)
	rig.evaluate_hand_grab_state(true, l_join_pose, true, r_join_pose)
	_check(skin.get_grab_hand_count() == 2, "Adding left hand inside 0.50m upgrades to 2-hand grab")
	_check((skin.get_world_pose_dict()["position"] as Vector3).distance_to(block_at_join["position"] as Vector3) < 0.002, "1->2 hand transition has zero position jump")

	# Pinch tiny (0.04m / 0.40m = 0.1x) -> clamps strictly to 0.55x of home_scale
	rig.evaluate_hand_grab_state(true, Transform3D(Basis.IDENTITY, join_l_pos + Vector3(0.18, 0.0, 0.0)), true, Transform3D(Basis.IDENTITY, join_r_pos - Vector3(0.18, 0.0, 0.0)))
	_check(absf(skin.get_relative_scale() - 0.55) < 0.005, "2-hand pinch clamps min scale to 0.55x (got %.3f)" % skin.get_relative_scale())

	# Spread huge (2.40m / 0.40m = 6.0x) -> clamps strictly to 2.40x of home_scale
	rig.evaluate_hand_grab_state(true, Transform3D(Basis.IDENTITY, join_l_pos + Vector3(-1.00, 0.0, 0.0)), true, Transform3D(Basis.IDENTITY, join_r_pos + Vector3(1.00, 0.0, 0.0)))
	_check(absf(skin.get_relative_scale() - 2.40) < 0.005, "2-hand spread clamps max scale to 2.40x (got %.3f)" % skin.get_relative_scale())

	# Check pure 2-hand static math for midpoint move + 360 flip
	var m_res: Dictionary = SkinLayerBlock.compute_two_hand_grab(
		Vector3(-0.2, 1.0, 0.0), Quaternion.IDENTITY,
		Vector3(0.2, 1.0, 0.0), Quaternion.IDENTITY,
		Vector3(0.2, 1.3, 0.4), Quaternion.IDENTITY,
		Vector3(-0.2, 1.3, 0.4), Quaternion.IDENTITY,
		Vector3(0.0, 1.0, 0.0), Quaternion.IDENTITY,
		1.0, 1.0
	)
	_check((m_res["position"] as Vector3).is_equal_approx(Vector3(0.0, 1.3, 0.4)), "2-hand midpoint translation exact")
	_check(absf((m_res["quat"] as Quaternion).get_angle() - PI) < 0.01, "2-hand 180-deg swap rotates full 180 deg")

	# 2 -> 1 transition (release right, keep left) -> zero jump
	var pose_before_2to1: Dictionary = skin.get_world_pose_dict()
	var l_hold := Transform3D(Basis.IDENTITY, join_l_pos + Vector3(-1.00, 0.0, 0.0))
	rig.evaluate_hand_grab_state(true, l_hold, false, Transform3D(Basis.IDENTITY, join_r_pos + Vector3(1.00, 0.0, 0.0)))
	_check(skin.get_grab_hand_count() == 1, "2->1 hand release stays in 1-hand grab")
	_check((skin.get_world_pose_dict()["position"] as Vector3).distance_to(pose_before_2to1["position"] as Vector3) < 0.002, "2->1 transition has zero jump")

	# --- 6. Release -> monotonic smooth lerp/slerp return (NO instant pop!) ---
	rig.evaluate_hand_grab_state(false, l_hold, false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(3, 0, 0)))
	_check(not skin.is_grabbed(), "Releasing all grips ends grab")
	_check(skin.is_returning_home(), "Release starts smooth return to home pose")
	var d0: float = skin.position.distance_to(home_pos)
	var a0: float = skin.basis.orthonormalized().get_rotation_quaternion().angle_to(home_quat)
	_check(d0 > 0.15 and a0 > 0.5, "Release does NOT pop instantly back to home (d=%.3f, a=%.3f)" % [d0, a0])

	await create_timer(0.14).timeout
	var d1: float = skin.position.distance_to(home_pos)
	var a1: float = skin.basis.orthonormalized().get_rotation_quaternion().angle_to(home_quat)
	_check(d1 < d0 and d1 > 0.02, "Position lerps monotonically mid-return (d0=%.3f -> d1=%.3f)" % [d0, d1])
	_check(a1 < a0 and a1 > 0.05, "Rotation slerps monotonically mid-return (a0=%.3f -> a1=%.3f)" % [a0, a1])

	# --- 7. Re-grab mid-return cancels return cleanly with zero jump ---
	var mid_pos: Vector3 = skin.position
	var mid_quat: Quaternion = skin.basis.orthonormalized().get_rotation_quaternion()
	var regrab_hand_pos: Vector3 = skin.get_world_visual_center() + Vector3(0.0, 0.0, 0.20)
	rig.evaluate_hand_grab_state(true, Transform3D(Basis.IDENTITY, regrab_hand_pos), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(3, 0, 0)))
	_check(skin.is_grabbed() and not skin.is_returning_home(), "Re-grab mid-return immediately cancels return lerp")
	_check(skin.position.distance_to(mid_pos) < 0.002, "Re-grab preserves exact mid-return position (zero jump)")
	_check(skin.basis.orthonormalized().get_rotation_quaternion().angle_to(mid_quat) < 0.002, "Re-grab preserves exact mid-return rotation")

	# Wait 0.2s while held -> position must NOT drift back toward home
	await create_timer(0.18).timeout
	_check(skin.position.distance_to(mid_pos) < 0.002, "Held block does not drift toward home")

	# --- 8. Release & settle completely at home pose ---
	rig.evaluate_hand_grab_state(false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(3, 0, 0)), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(3, 0, 0)))
	await create_timer(1.25).timeout
	_check(not skin.is_returning_home(), "Return completes cleanly and stops")
	_check(skin.position.distance_to(home_pos) <= 0.002, "Settled at exact home position")
	_check(skin.basis.orthonormalized().get_rotation_quaternion().angle_to(home_quat) <= 0.003, "Settled at exact home quaternion")
	_check(absf(skin.scale.x - home_scale) <= 0.002, "Settled at exact home scale")

	# --- 9. Chapter switch cancels active grab & updates home pose ---
	var ch03_near: Vector3 = skin.get_world_visual_center() + Vector3(0.0, 0.0, 0.20)
	rig.evaluate_hand_grab_state(true, Transform3D(Basis.IDENTITY, ch03_near), false, Transform3D(Basis.IDENTITY, far_hand_pos + Vector3(3, 0, 0)))
	_check(skin.is_grabbed(), "Grabbed Ch03 block before chapter switch")
	director.select_chapter(4) # Ch05 Avabhasini
	await process_frame
	_check(not skin.is_grabbed() and not rig.is_grabbing_block(), "Chapter switch cancels active grab in SkinLayerBlock & VRRig")
	_check(skin.position.distance_to(Vector3(-1.12, 0.94, 0.36)) < 0.002, "Ch05 sets new home pose accurately")

	# --- 10. Reset Pose button in ChapterControls returns displaced block ---
	skin.update_grab_transform(Vector3(-0.4, 1.5, 0.8), Quaternion(Vector3.UP, 1.4), home_scale * 1.4)
	_check(controls.press_button("reset_pose"), "ChapterControls reset_pose button enabled and fires")
	_check(skin.is_returning_home(), "Reset Pose triggers smooth return to home pose")
	await create_timer(1.25).timeout
	_check(not skin.is_returning_home() and skin.position.distance_to(Vector3(-1.12, 0.94, 0.36)) < 0.002, "Reset Pose returns cleanly to Ch05 home")

	# --- 11. Desktop ray-box & Shift+Drag / wheel clamp helpers ---
	var block_center: Vector3 = skin.get_world_visual_center()
	var ray_hit: Dictionary = skin.ray_intersects_block(block_center + Vector3(0.0, 0.0, 2.0), Vector3(0.0, 0.0, -1.0))
	_check(bool(ray_hit.get("hit", false)), "Desktop ray hits SkinLayerBlock bounds cleanly")
	var ray_miss: Dictionary = skin.ray_intersects_block(block_center + Vector3(4.0, 4.0, 2.0), Vector3(0.0, 0.0, -1.0))
	_check(not bool(ray_miss.get("hit", false)), "Desktop ray misses far off-block origin")

	# Direct desktop grab update checks free rotation & wheel clamp
	rig._desktop_grab_active = true
	rig._desktop_grab_pos = skin.global_position
	rig._desktop_grab_quat = skin.global_transform.basis.orthonormalized().get_rotation_quaternion()
	rig._desktop_grab_scale = skin.global_transform.basis.get_scale().x
	skin.begin_grab(1)
	rig._update_desktop_grab(Vector2(180.0, -140.0), false)
	_check(skin.global_transform.basis.orthonormalized().get_rotation_quaternion().angle_to(skin.get_home_pose()["quat"] as Quaternion) > 0.8,
		"Desktop Shift+Drag rotates freely in 3D")
	rig._try_desktop_wheel_scale(10.0)
	_check(absf(skin.get_relative_scale() - 2.40) < 0.01, "Desktop wheel up clamps at 2.40x")
	rig._try_desktop_wheel_scale(0.05)
	_check(absf(skin.get_relative_scale() - 0.55) < 0.01, "Desktop wheel down clamps at 0.55x")
	rig._end_desktop_grab()
	_check(skin.is_returning_home(), "Ending desktop drag starts smooth return")

	audio.set_ambience_enabled(false)
	audio.stop_all()
	main.queue_free()
	await process_frame
	await process_frame
	print("TASK-18 GRAB & RETURN TEST SUMMARY: %d passed, %d failed" % [_passed, _failed])
	quit(1 if _failed > 0 else 0)
