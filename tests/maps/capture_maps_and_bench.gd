extends SceneTree
## Captures rendered PNG screenshots (overview, orthographic top-down, and gameplay views)
## into docs/maps/screenshots/ and runs a real 4-viewport split-screen performance benchmark
## in GL Compatibility mode on the current machine.
## Run (requires display/GPU): godot --path . --script res://tests/maps/capture_maps_and_bench.gd

const OUT_DIR := "res://docs/maps/screenshots"


func _initialize() -> void:
	_run.call_deferred()


func _ensure_dir() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))


func _capture_view(vp: SubViewport, cam: Camera3D, eye: Vector3, target: Vector3, ortho_size: float, fov: float, filename: String) -> void:
	if ortho_size > 0.0:
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.size = ortho_size
		cam.global_position = eye
		cam.look_at(target, Vector3.FORWARD)
	else:
		cam.projection = Camera3D.PROJECTION_PERSPECTIVE
		cam.fov = fov
		cam.global_position = eye
		cam.look_at(target, Vector3.UP)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	for _i in range(4):
		await process_frame
	var img := vp.get_texture().get_image()
	var full_path := ProjectSettings.globalize_path(OUT_DIR.path_join(filename))
	var err := img.save_png(full_path)
	print("SCREENSHOT: ", filename, " (", img.get_width(), "x", img.get_height(), ") err=", err)


func _benchmark_four_views(arena: Node3D, label: String, cams_spec: Array[Dictionary], shrink: int, frames: int) -> Dictionary:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(grid)
	var world := arena.get_world_3d()
	var cameras: Array[Camera3D] = []
	for spec in cams_spec:
		var container := SubViewportContainer.new()
		container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		container.size_flags_vertical = Control.SIZE_EXPAND_FILL
		container.stretch = true
		container.stretch_shrink = shrink
		container.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		grid.add_child(container)
		var vp := SubViewport.new()
		vp.size = Vector2i(640 / shrink, 360 / shrink)
		vp.own_world_3d = false
		vp.world_3d = world
		vp.audio_listener_enable_3d = false
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		container.add_child(vp)
		var cam := Camera3D.new()
		cam.near = 0.035
		cam.far = 120.0
		cam.fov = 75.0
		vp.add_child(cam)
		cam.global_position = spec["eye"]
		cam.look_at(spec["target"], Vector3.UP)
		cam.current = true
		cameras.append(cam)

	# Warmup
	for _w in range(15):
		await process_frame

	var frame_times_ms: Array[float] = []
	var t_prev := Time.get_ticks_usec()
	for f in range(frames):
		# Gently pan cameras to exercise real frustum changes across all 4 viewports.
		for idx in range(cameras.size()):
			cameras[idx].rotate_y(0.008 * (1.0 if idx % 2 == 0 else -1.0))
		await process_frame
		var t_now := Time.get_ticks_usec()
		frame_times_ms.append(float(t_now - t_prev) / 1000.0)
		t_prev = t_now

	grid.queue_free()
	await process_frame

	frame_times_ms.sort()
	var total_ms := 0.0
	for ms in frame_times_ms:
		total_ms += ms
	var avg_ms := total_ms / float(frame_times_ms.size())
	var avg_fps := 1000.0 / maxf(0.001, avg_ms)
	var p95_ms := frame_times_ms[mini(frame_times_ms.size() - 1, int(floor(frame_times_ms.size() * 0.95)))]
	var p95_fps := 1000.0 / maxf(0.001, p95_ms)
	var max_ms := frame_times_ms[frame_times_ms.size() - 1]
	print("PERF_4VIEW [%s | shrink=%d]: avg_fps=%.1f (%.2f ms) | p95_fps=%.1f (%.2f ms) | max_frame=%.2f ms" % [
		label, shrink, avg_fps, avg_ms, p95_fps, p95_ms, max_ms
	])
	return {"avg_fps": avg_fps, "avg_ms": avg_ms, "p95_fps": p95_fps, "p95_ms": p95_ms, "max_ms": max_ms}


func _run() -> void:
	_ensure_dir()
	DisplayServer.window_set_size(Vector2i(1280, 720))
	await process_frame

	# 1. Freight District screenshots & 4-view benchmark
	var freight := (load("res://maps/freight_district.tscn") as PackedScene).instantiate() as FreightDistrictArena
	root.add_child(freight)
	await process_frame

	var cap_vp := SubViewport.new()
	cap_vp.size = Vector2i(1280, 720)
	cap_vp.own_world_3d = false
	cap_vp.world_3d = freight.get_world_3d()
	root.add_child(cap_vp)
	var cap_cam := Camera3D.new()
	cap_cam.near = 0.05
	cap_cam.far = 220.0
	cap_vp.add_child(cap_cam)
	cap_cam.current = true

	await _capture_view(cap_vp, cap_cam, Vector3(-56, 46, 52), Vector3(0, 0, 0), 0.0, 62.0, "freight_overview.png")
	await _capture_view(cap_vp, cap_cam, Vector3(0, 90, 0), Vector3(0, 0, 0), 96.0, 60.0, "freight_topdown.png")
	await _capture_view(cap_vp, cap_cam, Vector3(-31, 4.2, 2.0), Vector3(12, 2.6, -4.0), 0.0, 76.0, "freight_street.png")
	await _capture_view(cap_vp, cap_cam, Vector3(-30, 5.5, -28.0), Vector3(10, 2.0, -28.0), 0.0, 76.0, "freight_railyard.png")
	cap_vp.queue_free()
	await process_frame

	var freight_cams: Array[Dictionary] = [
		{"eye": Vector3(-40, 2.5, -20), "target": Vector3(0, 2, -20)},
		{"eye": Vector3(40, 2.5, 20), "target": Vector3(0, 2, 20)},
		{"eye": Vector3(-24, 2.5, 2), "target": Vector3(20, 2, 0)},
		{"eye": Vector3(14, 5.2, 20), "target": Vector3(-14, 4, 18)},
	]
	await _benchmark_four_views(freight, "FreightDistrict", freight_cams, 2, 90)
	await _benchmark_four_views(freight, "FreightDistrict", freight_cams, 1, 90)
	freight.queue_free()
	await process_frame

	# 2. Ballistic District screenshots & 4-view benchmark
	var ballistic := (load("res://maps/ballistic_district.tscn") as PackedScene).instantiate() as BallisticDistrictArena
	root.add_child(ballistic)
	await process_frame

	cap_vp = SubViewport.new()
	cap_vp.size = Vector2i(1280, 720)
	cap_vp.own_world_3d = false
	cap_vp.world_3d = ballistic.get_world_3d()
	root.add_child(cap_vp)
	cap_cam = Camera3D.new()
	cap_cam.near = 0.05
	cap_cam.far = 220.0
	cap_vp.add_child(cap_cam)
	cap_cam.current = true

	await _capture_view(cap_vp, cap_cam, Vector3(-52, 44, 48), Vector3(0, 0, 0), 0.0, 62.0, "ballistic_overview.png")
	await _capture_view(cap_vp, cap_cam, Vector3(0, 90, 0), Vector3(0, 0, 0), 86.0, 60.0, "ballistic_topdown.png")
	await _capture_view(cap_vp, cap_cam, Vector3(-13, 5.2, -11), Vector3(4, 1.8, 4), 0.0, 76.0, "ballistic_courtyard.png")
	await _capture_view(cap_vp, cap_cam, Vector3(-22, 4.4, -31), Vector3(10, 2.2, -33), 0.0, 76.0, "ballistic_wallrun_north.png")
	cap_vp.queue_free()
	await process_frame

	var ballistic_cams: Array[Dictionary] = [
		{"eye": Vector3(-38, 2.5, -5), "target": Vector3(-15, 2, 0)},
		{"eye": Vector3(38, 2.5, 5), "target": Vector3(15, 2, 0)},
		{"eye": Vector3(-12, 5.0, -10), "target": Vector3(6, 1.8, 6)},
		{"eye": Vector3(-18, 5.2, 18), "target": Vector3(18, 3.6, 18)},
	]
	await _benchmark_four_views(ballistic, "BallisticDistrict", ballistic_cams, 2, 90)
	await _benchmark_four_views(ballistic, "BallisticDistrict", ballistic_cams, 1, 90)
	ballistic.queue_free()
	await process_frame

	print("CAPTURE & 4-VIEW BENCHMARK COMPLETE")
	quit(0)
