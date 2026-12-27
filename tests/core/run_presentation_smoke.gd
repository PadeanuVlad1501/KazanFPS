extends SceneTree
## Actual two-player game, with presentation checks independent of arena layout.

var checks := 0
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: ", message)

func _frames(num: int) -> void:
	for i in range(num):
		await physics_frame
		await process_frame

func _run() -> void:
	var game := (load("res://ui/local_game.tscn") as PackedScene).instantiate() as KazanLocalGame
	root.add_child(game)
	await process_frame
	game.join_device(10)
	game.join_device(11)
	game.loadouts[1] = 1
	game.loadouts[2] = 4
	_check(game.start_match(), "Two-player live game starts")
	await _frames(8)
	var match_node := game.match_node
	var p1 := match_node.players[1]
	var p2 := match_node.players[2]
	var h1 := game.views.huds[1]
	var h2 := game.views.huds[2]
	var meshes := p1.visual.find_children("*", "MeshInstance3D", true, false)
	_check(meshes.size() == 6, "Original model batches geometry into six movable joint meshes")
	var triangles := 0
	for mesh: MeshInstance3D in meshes:
		_check(mesh.layers == 1 << p1.slot_id and mesh.mesh != null, "Body mesh remains isolated to player body layer")
		triangles += mesh.mesh.surface_get_array_len(0) / 3
	_check(triangles > 0 and triangles <= 500, "Model has bounded triangle count")
	_check((game.views.cameras[1].cull_mask & (1 << p1.slot_id)) == 0 and (game.views.cameras[2].cull_mask & (1 << p1.slot_id)) != 0, "Own body hidden, opponent sees model")
	_check(h1.top.text.contains("+50") and not h2.top.text.contains("+50"), "HUD distinguishes Reaper overhealth")
	var v := p1.visual
	v.animate(0.1, Vector3(0, 0, -14), true, false, false, 14)
	_check(v.pose == KazanOperatorVisual.Pose.WALK and not is_zero_approx(v.legs[0].rotation.x), "Walking pose animates legs")
	v.animate(0.1, Vector3(0, 0, -22), true, false, false, 14)
	_check(v.pose == KazanOperatorVisual.Pose.RUN, "Sprint poses independently")
	v.animate(0.1, Vector3(0, 0, -4), true, true, false, 14)
	_check(v.pose == KazanOperatorVisual.Pose.CROUCH, "Crouch pose")
	v.animate(0.1, Vector3(0, 0, -22), true, true, true, 14)
	_check(v.pose == KazanOperatorVisual.Pose.SLIDE and v.legs[0].rotation.x > 0.4, "Slide extends legs forward")
	v.animate(0.1, Vector3(0, 5, -12), false, false, false, 14)
	_check(v.pose == KazanOperatorVisual.Pose.AIR, "Jump pose")
	p1.health.end_protection()
	p2.health.end_protection()
	var hit := DamageEvent.new()
	hit.source_id = 2
	hit.weapon_id = &"chimera"
	hit.amount = 25.0
	_check(match_node.combat.try_apply_damage(1, hit), "Authoritative damage lands")
	await _frames(2)
	_check(h1.damage_notice.text.contains("25") and h2.damage_notice.text.is_empty() and p2.hit_marker_left > 0.0, "Damage and hit marker isolated to correct players")
	await _frames(35)
	_check(h1.damage_notice.text.is_empty(), "Damage notice expires")
	_check(p1.inventory.try_switch(2), "Reaper unequip succeeds")
	await _frames(2)
	_check(h1.damage_notice.text.is_empty() and not h1.top.text.contains("+"), "Overhealth removal does not fake damage")
	hit.source_id = 1
	hit.amount = 150.0
	_check(match_node.combat.try_apply_damage(2, hit), "Actual fatal hit accepted")
	await _frames(2)
	_check(h1.kill_notice.text == "ELIMINATION" and h2.kill_notice.text.is_empty(), "Kill confirmation belongs to scorer")
	_check(not p2.visual.visible and h2.center.text.contains("RESPAWN"), "Dead player model hidden and countdown shown")
	await _frames(190)
	_check(p2.visual.visible and p2.health.alive and p2.visual.pose == KazanOperatorVisual.Pose.IDLE, "Respawn restores visible idle model")
	_check(h1.kill_notice.text.is_empty(), "Kill notice expires")
	game._return_lobby()
	game.queue_free()
	await process_frame
	print("PRESENTATION SMOKE: checks=", checks, " failures=", failures, " model_triangles=", triangles)
	quit(0 if failures == 0 else 1)
