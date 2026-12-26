extends SceneTree
## Async physics regression companion (root test runner is synchronous).
## godot --headless --path . --script res://tests/weapons/run_physics.gd

var checks := 0
var failures := 0
var host: Node3D
var service: ArsenalRecordingService
var ctx: ArsenalSandboxContext


func _initialize() -> void:
	_run.call_deferred()


func _check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: ", message)


func _fixture() -> void:
	host = Node3D.new()
	root.add_child(host)
	service = ArsenalRecordingService.new()
	host.add_child(service)
	ctx = ArsenalSandboxContext.new()
	ctx.combat = service
	ctx.projectile_parent = host
	ctx.aim_origin = Vector3.ZERO


func _body(point: Vector3, size: Vector3, target_id: int = 0) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = point
	if target_id > 0:
		body.set_meta(&"target_id", target_id)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	host.add_child(body)
	if target_id > 0:
		ctx.targets.append(body)
	if target_id == ctx.owner_id:
		ctx.shooter_rids.append(body.get_rid())
	return body


func _settle(ticks: int = 3) -> void:
	for i in range(ticks):
		await physics_frame
		await process_frame


func _bolt(speed: float = 600.0, life: float = 2.0) -> MoonbladeProjectile:
	var bolt := MoonbladeProjectile.new()
	bolt.configure(1, Vector3.FORWARD, 60.0, speed, life, service)
	host.add_child(bolt)
	bolt.global_position = Vector3.ZERO
	return bolt


func _run() -> void:
	_fixture()
	_body(Vector3.ZERO, Vector3(.3, .3, .3), 1)
	_body(Vector3(0, 0, -3), Vector3(1, 1, .02), 2)
	await _settle()
	var bolt := _bolt()
	ctx.active = false
	await _settle()
	_check(not is_instance_valid(bolt), "Swept 600 m/s bolt hits 2cm target rather than tunneling")
	_check(service.accepted_damage.size() == 1, "Shooter collider ignored, delayed hit once after context inactive")
	if service.accepted_damage.size() == 1:
		var hit := service.accepted_damage[0]
		_check(hit["source_id"] == 1 and hit["target_id"] == 2 and hit["amount"] == 60 and hit["weapon_id"] == &"moonblade", "Correct stable attribution after death")
	host.free()
	await _settle()

	_fixture()
	_body(Vector3.ZERO, Vector3(.3, .3, .3), 1)
	_body(Vector3(0, 0, -.5), Vector3(1, 1, .015))
	_body(Vector3(0, 0, -2.0), Vector3(1, 1, .02), 2)
	await _settle()
	bolt = _bolt()
	await _settle()
	_check(not is_instance_valid(bolt) and service.accepted_damage.is_empty(), "Thin wall before player consumes fast bolt")
	var gun := WeaponCatalog.new().instantiate_weapon(4) as ArsenalWeapon
	host.add_child(gun)
	gun.equip(ctx)
	var frame := InputFrame.new()
	frame.primary_pressed = true
	frame.secondary_pressed = true
	frame.secondary_held = true
	gun.step_input(frame, 0.016)
	_check(service.accepted_damage.is_empty() and gun.ammo == 30, "Sniper uses eye ray; close wall blocks shot")
	var melee := WeaponCatalog.new().instantiate_weapon(1) as ArsenalWeapon
	host.add_child(melee)
	melee.equip(ctx)
	melee.step_input(frame, .016)
	_check(service.accepted_damage.is_empty(), "Melee fixture correctly excludes occluded target")
	host.free()
	await _settle()

	_fixture()
	_body(Vector3(0, 0, -1), Vector3(1, 1, .02), 2)
	_body(Vector3(0, 0, -2), Vector3(1, 1, .02), 3)
	service.denied_targets = [2]
	await _settle()
	bolt = _bolt()
	await _settle()
	_check(not is_instance_valid(bolt) and service.accepted_damage.is_empty() and service.attempts == [2], "Denied player hit consumes bolt; no bypass")
	host.free()
	await _settle()

	_fixture()
	_body(Vector3(0, 0, -2.5), Vector3(.3, .3, .3), 2)
	_body(Vector3(4, 0, -1), Vector3(.3, .3, .3), 3)
	_body(Vector3(0, 0, -7), Vector3(.3, .3, .3), 4)
	await _settle()
	var reaper := WeaponCatalog.new().instantiate_weapon(1) as ArsenalWeapon
	host.add_child(reaper)
	reaper.equip(ctx)
	var attack := InputFrame.new()
	attack.primary_pressed = true
	reaper.step_input(attack, 0.016)
	_check(service.attempts == [2], "Visible in-range target hit; outside-cone and out-of-range not hit")
	_check(service.accepted_damage.size() == 1 and service.accepted_damage[0]["poison_dps"] == 2, "Poison request uses real geometry query")
	host.free()
	await _settle()

	_fixture()
	await _settle()
	bolt = _bolt(28, .04)
	await _settle(8)
	_check(not is_instance_valid(bolt) and service.accepted_damage.is_empty(), "Projectile lifetime expiry")
	bolt = _bolt(28, 2)
	service.free()
	await _settle()
	_check(not is_instance_valid(bolt), "Invalid match service despawns bolt")
	ArsenalEffect.burst(host, Vector3.ZERO, Color.WHITE, .04)
	await _settle(8)
	_check(get_nodes_in_group(ArsenalEffect.GROUP).is_empty(), "Transient effects expire")
	host.free()
	print("PHYSICS RESULT: checks=", checks, " failures=", failures)
	quit(0 if failures == 0 else 1)
